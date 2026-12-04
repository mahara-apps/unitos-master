import { createFileRoute } from "@tanstack/react-router";
import { assertCronRequest } from "@/lib/cron-auth.server";

/**
 * Envia por e-mail os avisos de tarefa/menção/prazo pendentes, agrupados por
 * pessoa. Ligado sob demanda pelo trigger de notifications e desligado quando
 * a fila esvazia. Autenticação: `x-cron-secret` (CRON_SECRET).
 */
export const Route = createFileRoute("/api/public/cron/notification-emails")({
  server: {
    handlers: {
      POST: async ({ request }) => {
        const denied = assertCronRequest(request);
        if (denied) return denied;
        const { drainNotificationEmails } = await import("@/lib/notification-email.server");
        const result = await drainNotificationEmails();
        return new Response(JSON.stringify({ ok: true, result }), {
          status: 200,
          headers: { "content-type": "application/json" },
        });
      },
    },
  },
});
