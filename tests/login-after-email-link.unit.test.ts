import { describe, it, expect, vi, beforeEach } from "vitest";
import { readFileSync } from "node:fs";

const auth = { getUser: vi.fn(), getSession: vi.fn(), signOut: vi.fn() };
vi.mock("@/integrations/supabase/client", () => ({ supabase: { auth } }));

describe("login vindo do link do e-mail (checagem anterior sem sessão)", () => {
  beforeEach(() => { vi.resetModules(); auth.getUser.mockReset(); });

  it("após o login, a resposta 'ninguém logado' em cache não é reaproveitada", async () => {
    auth.getUser.mockResolvedValueOnce({ data: { user: null }, error: null });
    const mod = await import("@/lib/auth-cache");
    expect(await mod.getCachedUser()).toBeNull(); // gate antes do login
    auth.getUser.mockResolvedValue({ data: { user: { id: "kelly" } }, error: null });
    expect(await mod.getCachedUser()).toBeNull(); // cache de 60 s ainda vale (era o bug)
    mod.clearCachedUser(); // o que o formulário de login faz agora
    expect((await mod.getCachedUser())?.id).toBe("kelly");
  });

  it("o gate reconsulta sem cache e nunca desloga globalmente", () => {
    const gate = readFileSync("src/routes/_authenticated/route.tsx", "utf8");
    expect(gate).toContain("getCachedUser({ force: true })");
    expect(gate).not.toMatch(/auth\.signOut\(\)/);
    const form = readFileSync("src/components/login-form.tsx", "utf8");
    expect(form).toMatch(/clearCachedUser\(\);[\s\S]*getCachedPortalAccess\(\)/);
  });
});
