/**
 * E-mail dos avisos de tarefa/menção/prazo. Fila implícita em
 * `notifications.emailed_at`: o trigger liga a rotina ao inserir um aviso e a
 * rotina se desliga sozinha quando não há mais pendências.
 *
 * Agrupa por pessoa+workspace (projeto criado por modelo = um e-mail só) e
 * espera 2 minutos desde o aviso mais novo para juntar atribuições em série.
 */
import { allowsEmail, EMAIL_NOTIFICATION_KINDS } from "@/lib/notification-prefs";

type Row = {
  id: string;
  user_id: string;
  brand_id: string | null;
  kind: string;
  title: string;
  body: string | null;
  href: string | null;
  created_at: string;
  read_at: string | null;
};

export type DigestItem = { kind: string; title: string; body: string | null; href: string | null };

const KIND_LABEL: Record<string, string> = {
  assignment: "Atribuída a você",
  mention: "Você foi mencionado",
  deadline: "Prazo próximo",
};

function esc(v: string): string {
  return v.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);
}

export function digestSubject(items: DigestItem[]): string {
  if (items.length === 1) {
    const it = items[0]!;
    if (it.kind === "mention") return "Você foi mencionado em uma tarefa";
    if (it.kind === "deadline") return `Prazo próximo: ${it.body ?? it.title}`;
    return `Você foi marcado em uma tarefa: ${it.body ?? it.title}`;
  }
  return `Você tem ${items.length} novos avisos de tarefas`;
}

export function digestHtml(items: DigestItem[], appUrl: string, name: string | null): string {
  const base = appUrl.replace(/\/$/, "");
  const rows = items
    .map((it) => {
      const link = it.href && it.href.startsWith("/") ? base + it.href : base + "/notifications";
      return `<tr><td style="padding:12px 0;border-bottom:1px solid #eeeeee">
<div style="font-size:12px;color:#6b7280">${esc(KIND_LABEL[it.kind] ?? it.title)}</div>
<div style="font-size:15px;color:#111827;margin:2px 0 6px">${esc(it.body || it.title)}</div>
<a href="${esc(link)}" style="font-size:13px;color:#2563eb">Abrir no Unitos</a></td></tr>`;
    })
    .join("");
  return `<!doctype html><html lang="pt-BR"><body style="background:#ffffff;font-family:Arial,sans-serif;margin:0;padding:24px">
<div style="max-width:560px;margin:0 auto">
<p style="font-size:15px;color:#111827">${name ? `Olá, ${esc(name)}!` : "Olá!"}</p>
<p style="font-size:14px;color:#374151">${items.length === 1 ? "Você tem um novo aviso:" : `Você tem ${items.length} novos avisos:`}</p>
<table width="100%" cellpadding="0" cellspacing="0">${rows}</table>
<p style="font-size:12px;color:#9ca3af;margin-top:24px">Para parar de receber por e-mail, desligue "Também por e-mail" em Configurações › Notificações.</p>
</div></body></html>`;
}

export async function drainNotificationEmails(): Promise<{ sent: number; skipped: number; pending: boolean }> {
  const { supabaseAdmin } = await import("@/integrations/supabase/client.server");
  const { sendBrandEmail } = await import("@/lib/email/resend.server");
  const db = supabaseAdmin as any;

  const since = new Date(Date.now() - 24 * 3600_000).toISOString();
  const { data, error } = await db
    .from("notifications")
    .select("id,user_id,brand_id,kind,title,body,href,created_at,read_at")
    .is("emailed_at", null)
    .in("kind", EMAIL_NOTIFICATION_KINDS as unknown as string[])
    .gte("created_at", since)
    .order("created_at", { ascending: true })
    .limit(500);
  if (error) throw error;
  const rows = (data ?? []) as Row[];

  const groups = new Map<string, Row[]>();
  for (const r of rows) {
    const k = `${r.user_id}|${r.brand_id ?? ""}`;
    groups.set(k, [...(groups.get(k) ?? []), r]);
  }

  const { data: inst } = await db.from("installation").select("app_url").limit(1).maybeSingle();
  const appUrl = (inst?.app_url as string | null) ?? "";
  const settleMs = 2 * 60_000;
  let sent = 0;
  let skipped = 0;
  let pending = false;

  for (const list of groups.values()) {
    const newest = Math.max(...list.map((r) => Date.parse(r.created_at)));
    if (Date.now() - newest < settleMs) {
      pending = true;
      continue;
    }
    const first = list[0]!;
    // Claim atômico: só quem marca emailed_at envia (evita e-mail duplicado).
    const ids = list.map((r) => r.id);
    const { data: claimed } = await db
      .from("notifications")
      .update({ emailed_at: new Date().toISOString() })
      .in("id", ids)
      .is("emailed_at", null)
      .select("id");
    const claimedIds = new Set(((claimed ?? []) as Array<{ id: string }>).map((c) => c.id));
    const mine = list.filter((r) => claimedIds.has(r.id) && !r.read_at);
    if (mine.length === 0 || !first.brand_id || !appUrl) {
      skipped += list.length;
      continue;
    }
    const { data: prof } = await db
      .from("user_profiles")
      .select("full_name,notification_prefs")
      .eq("id", first.user_id)
      .maybeSingle();
    const allowed = mine.filter((r) => allowsEmail(prof?.notification_prefs, r.kind));
    if (allowed.length === 0) {
      skipped += mine.length;
      continue;
    }
    const { data: u } = await db.auth.admin.getUserById(first.user_id);
    const to = u?.user?.email as string | undefined;
    if (!to) {
      skipped += allowed.length;
      continue;
    }
    const items: DigestItem[] = allowed.map((r) => ({ kind: r.kind, title: r.title, body: r.body, href: r.href }));
    const res = await sendBrandEmail(db, first.brand_id, {
      to,
      subject: digestSubject(items),
      html: digestHtml(items, appUrl, (prof?.full_name as string | null) ?? null),
    });
    if (res.sent) sent += 1;
    else skipped += allowed.length;
  }

  if (!pending) await db.rpc("notification_email_drain_off");
  return { sent, skipped, pending };
}
