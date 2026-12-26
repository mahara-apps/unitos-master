import { z } from "zod";

export const ZAPGRUPOS_ACCOUNT_ID = "17841432657589011";
export const ZAPGRUPOS_TARGET = "https://zapgruposapp.lovable.app/api/public/instagram";
export const metaWebhookSchema = z.object({
  object: z.string().optional(),
  entry: z.array(z.object({
    id: z.string(),
    time: z.number().optional(),
    changes: z.array(z.object({ field: z.string(), value: z.unknown() }).passthrough()).optional(),
    messaging: z.array(z.unknown()).optional(),
  }).passthrough()).optional(),
}).passthrough();
export type MetaWebhookPayload = z.infer<typeof metaWebhookSchema>;

export async function verifyMetaSignature(secret: string, body: ArrayBuffer, signature: string) {
  if (!/^sha256=[a-f0-9]{64}$/.test(signature)) return false;
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = await crypto.subtle.sign("HMAC", key, body);
  const expected = Array.from(new Uint8Array(mac), b => b.toString(16).padStart(2, "0")).join("");
  let diff = 0;
  for (let i = 0; i < expected.length; i++) diff |= expected.charCodeAt(i) ^ signature.charCodeAt(i + 7);
  return diff === 0;
}

export type RelayAttempt = {
  target: string;
  account_id: string;
  comment_ids: string[];
  attempted_at: string;
  attempt: number;
  http_status: number | null;
  ok: boolean;
  error: string | null;
};

/** Only called after signature validation; retries never invoke local processing. */
export async function relayToZapGrupos(opts: {
  body: ArrayBuffer;
  signature: string;
  contentType: string | null;
  payload: z.infer<typeof metaWebhookSchema>;
  headers: Headers;
  fetchImpl?: typeof fetch;
  record?: (result: RelayAttempt) => Promise<void>;
}): Promise<RelayAttempt[]> {
  const entries = opts.payload.entry ?? [];
  if (opts.payload.object !== "instagram" ||
      !entries.some(e => e.id === ZAPGRUPOS_ACCOUNT_ID) ||
      opts.headers.has("x-zapgrupos-ingress") ||
      opts.headers.get("x-unitos-meta-forward") === "1") return [];
  const commentIds = entries.filter(e => e.id === ZAPGRUPOS_ACCOUNT_ID).flatMap(e =>
    (e.changes ?? []).flatMap(c => {
      if (c.field !== "comments" || !c.value || typeof c.value !== "object") return [];
      const id = (c.value as Record<string, unknown>)["id"];
      return typeof id === "string" ? [id] : [];
    }));
  const results: RelayAttempt[] = [];
  // A signature covers the entire batch. Do not leak unrelated accounts to this destination.
  const mixedAccounts = entries.some(e => e.id !== ZAPGRUPOS_ACCOUNT_ID);
  for (let attempt = 1; attempt <= (mixedAccounts ? 1 : 3); attempt++) {
    const result: RelayAttempt = {
      target: ZAPGRUPOS_TARGET, account_id: ZAPGRUPOS_ACCOUNT_ID,
      comment_ids: [...new Set(commentIds)], attempted_at: new Date().toISOString(),
      attempt, http_status: null, ok: false, error: null,
    };
    if (mixedAccounts) result.error = "mixed_accounts_not_authorized";
    else {
      try {
        const headers = new Headers({
          "X-Hub-Signature-256": opts.signature,
          "X-ZapGrupos-Ingress": "unitos-relay",
        });
        if (opts.contentType !== null) headers.set("Content-Type", opts.contentType);
        const response = await (opts.fetchImpl ?? fetch)(ZAPGRUPOS_TARGET, {
          method: "POST", body: opts.body, headers, redirect: "manual",
          signal: AbortSignal.timeout(1500),
        });
        result.http_status = response.status;
        result.ok = response.ok;
        result.error = response.ok ? null : "destination_http_error";
        try { await response.body?.cancel(); } catch { /* HTTP outcome is already known. */ }
      } catch {
        // Never log response bodies or exception messages that might contain credentials.
        result.error = "transport_error";
      }
    }
    results.push(result);
    (result.ok ? console.info : console.error)("[meta.zapgrupos.relay]", JSON.stringify(result));
    try { await opts.record?.(result); } catch { console.error("[meta.zapgrupos.relay] audit_write_failed"); }
    if (result.ok || mixedAccounts || (result.http_status !== null &&
        result.http_status !== 429 && result.http_status < 500)) break;
  }
  return results;
}