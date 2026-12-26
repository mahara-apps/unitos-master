import { beforeEach, describe, expect, it, vi } from "vitest";
import { createHmac } from "node:crypto";
import { metaWebhookSchema, relayToZapGrupos, verifyMetaSignature, ZAPGRUPOS_ACCOUNT_ID, ZAPGRUPOS_TARGET } from "@/lib/meta/zapgrupos-relay.server";

const state = vi.hoisted(() => ({
  lookup: vi.fn(), publish: vi.fn(), audit: vi.fn(),
}));
vi.mock("@tanstack/react-router", () => ({ createFileRoute: () => (config: unknown) => config }));
vi.mock("@/lib/meta/app-config.server", () => ({ resolveMetaAppCredentials: async () => ({ appSecret: "test-only-secret" }) }));
vi.mock("@/integrations/supabase/client.server", () => ({ supabaseAdmin: {
  from: () => ({ select: () => ({ eq: () => ({ eq: () => ({ in: state.lookup }) }) }) }),
} }));
vi.mock("@/lib/brain/api", () => ({ brain: { events: { publish: state.publish } } }));
vi.mock("@/lib/operational-audit.server", () => ({ logOperationalEvent: state.audit }));
vi.mock("@/lib/meta/installation.server", () => ({
  isForwardedWebhook: () => false, loadRegisteredInstallationPeers: async () => [],
  mergePeers: () => [], parseInstallationPeers: () => [], forwardMetaWebhook: vi.fn(),
}));

const raw = ` { "object":"instagram", "entry":[{"id":"${ZAPGRUPOS_ACCOUNT_ID}","changes":[{"field":"comments","value":{"id":"test-comment-123","text":"Teste — não acionar campanha"}}]}] }\n`;
const body = () => new TextEncoder().encode(raw).buffer as ArrayBuffer;
const signature = createHmac("sha256", "test-only-secret").update(raw).digest("hex");
const options = () => ({ body: body(), signature: `sha256=${signature}`, contentType: "application/json; charset=utf-8",
  payload: metaWebhookSchema.parse(JSON.parse(raw)), headers: new Headers() });
async function invoke(request: Request) {
  const { Route } = await import("@/routes/api/public/meta/webhook");
  return (Route as unknown as { server: { handlers: { POST: (input: { request: Request }) => Promise<Response> } } }).server.handlers.POST({ request });
}
const request = (sig = `sha256=${signature}`) => new Request("https://unitos-master.lovable.app/api/public/meta/webhook", {
  method: "POST", headers: { "X-Hub-Signature-256": sig, "Content-Type": options().contentType }, body: body(),
});
beforeEach(() => {
  vi.restoreAllMocks(); vi.unstubAllGlobals();
  state.lookup.mockReset().mockResolvedValue({ data: [{ external_id: ZAPGRUPOS_ACCOUNT_ID, id: "connection", brand_id: "brand" }], error: null });
  state.publish.mockReset().mockResolvedValue(undefined); state.audit.mockReset().mockResolvedValue(undefined);
  vi.spyOn(console, "info").mockImplementation(() => {}); vi.spyOn(console, "error").mockImplementation(() => {});
  vi.spyOn(console, "warn").mockImplementation(() => {});
});
describe("ZapGrupos authorized distribution", () => {
  it("uses only the authorized Lovable destination", () => {
    expect(ZAPGRUPOS_TARGET).toBe("https://zapgruposapp.lovable.app/api/public/instagram");
  });
  it("validates the exact original bytes, rejects modified bodies and invalid signatures", async () => {
    expect(await verifyMetaSignature("test-only-secret", body(), `sha256=${signature}`)).toBe(true);
    expect(await verifyMetaSignature("test-only-secret", new TextEncoder().encode(raw.trim()).buffer, `sha256=${signature}`)).toBe(false);
    expect(await verifyMetaSignature("test-only-secret", body(), "sha256=bad")).toBe(false);
  });
  it("relays a locally recognized account without reserializing or forwarding credentials", async () => {
    const fetcher = vi.fn().mockResolvedValue(new Response("ok", { status: 200 })); vi.stubGlobal("fetch", fetcher);
    expect((await invoke(request())).status).toBe(200);
    expect(fetcher).toHaveBeenCalledTimes(1);
    const [url, init] = fetcher.mock.calls[0]!;
    expect(url).toBe(ZAPGRUPOS_TARGET);
    expect(new Uint8Array(init.body)).toEqual(new Uint8Array(body()));
    expect(Object.fromEntries(init.headers)).toEqual({
      "content-type": options().contentType, "x-hub-signature-256": `sha256=${signature}`, "x-zapgrupos-ingress": "unitos-relay",
    });
    expect(init.redirect).toBe("manual"); expect(state.publish).toHaveBeenCalledTimes(1);
    expect(state.audit).toHaveBeenCalledWith(expect.objectContaining({ operation: "webhook.zapgrupos.relay",
      metadata: expect.objectContaining({ http_status: 200, comment_ids: ["test-comment-123"], attempted_at: expect.any(String) }) }));
  });
  it("rejects invalid signature before any forwarding or local work", async () => {
    const fetcher = vi.fn(); vi.stubGlobal("fetch", fetcher);
    expect((await invoke(request("sha256=bad"))).status).toBe(401);
    expect(fetcher).not.toHaveBeenCalled(); expect(state.lookup).not.toHaveBeenCalled(); expect(state.publish).not.toHaveBeenCalled();
  });
  it("retries transport failure only three times and processes locally only once", async () => {
    const fetcher = vi.fn().mockRejectedValue(new Error("secret must not be logged")); vi.stubGlobal("fetch", fetcher);
    expect((await invoke(request())).status).toBe(200);
    expect(fetcher).toHaveBeenCalledTimes(3); expect(state.publish).toHaveBeenCalledTimes(1);
    const relays = state.audit.mock.calls.map(c => c[0]).filter(c => c.operation === "webhook.zapgrupos.relay");
    expect(relays).toHaveLength(3);
    expect(relays.every(r => r.outcome === "error" && r.metadata.http_status === null)).toBe(true);
    expect(JSON.stringify(relays)).not.toContain("secret must not be logged");
  });
  it("relays even when local lookup fails", async () => {
    state.lookup.mockResolvedValue({ data: null, error: { message: "lookup unavailable" } });
    const fetcher = vi.fn().mockResolvedValue(new Response("ok")); vi.stubGlobal("fetch", fetcher);
    await invoke(request()); expect(fetcher).toHaveBeenCalledTimes(1); expect(state.publish).not.toHaveBeenCalled();
  });
  it("retries 503 then records 204 success, stops on permanent 401", async () => {
    const fetcher = vi.fn().mockResolvedValueOnce(new Response(null, { status: 503 })).mockResolvedValueOnce(new Response(null, { status: 204 }));
    expect((await relayToZapGrupos({ ...options(), fetchImpl: fetcher })).map(r => [r.http_status, r.ok])).toEqual([[503, false], [204, true]]);
    const denied = vi.fn().mockResolvedValue(new Response(null, { status: 401 }));
    expect((await relayToZapGrupos({ ...options(), fetchImpl: denied }))[0]?.ok).toBe(false); expect(denied).toHaveBeenCalledTimes(1);
  });
  it("ignores other accounts, empty batches and forwarded copies; blocks mixed accounts", async () => {
    const fetcher = vi.fn();
    for (const payload of [{ object: "instagram", entry: [] }, { object: "instagram", entry: [{ id: "other" }] }])
      expect(await relayToZapGrupos({ ...options(), payload, fetchImpl: fetcher })).toEqual([]);
    expect(await relayToZapGrupos({ ...options(), headers: new Headers({ "X-ZapGrupos-Ingress": "unitos-relay" }), fetchImpl: fetcher })).toEqual([]);
    const mixed = await relayToZapGrupos({ ...options(), payload: { object: "instagram", entry: [{ id: ZAPGRUPOS_ACCOUNT_ID }, { id: "other" }] }, fetchImpl: fetcher });
    expect(mixed[0]?.error).toBe("mixed_accounts_not_authorized"); expect(fetcher).not.toHaveBeenCalled();
  });
  it("records timeouts and exhausted 429 without reporting success", async () => {
    const timeout = vi.fn().mockRejectedValue(new DOMException("deadline", "TimeoutError"));
    const failed = await relayToZapGrupos({ ...options(), fetchImpl: timeout });
    expect(failed).toHaveLength(3); expect(failed.every(r => !r.ok && r.http_status === null && r.error === "transport_error")).toBe(true);
    const rateLimited = vi.fn().mockResolvedValue(new Response(null, { status: 429 }));
    const limited = await relayToZapGrupos({ ...options(), fetchImpl: rateLimited });
    expect(limited).toHaveLength(3); expect(limited.every(r => !r.ok && r.http_status === 429)).toBe(true);
  });
  it("does not invent Content-Type when absent and records failure without affecting success", async () => {
    const fetcher = vi.fn().mockResolvedValue(new Response(null, { status: 200 }));
    const result = await relayToZapGrupos({ ...options(), contentType: null, fetchImpl: fetcher,
      record: async () => { throw new Error("audit unavailable"); } });
    expect(result[0]?.ok).toBe(true);
    expect(fetcher.mock.calls[0]?.[1].headers.has("content-type")).toBe(false);
  });
});