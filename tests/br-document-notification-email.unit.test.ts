import { describe, expect, it } from "vitest";
import { documentError, isValidCnpj, isValidCpf, maskCpf } from "@/lib/br-document";
import { allowsEmail } from "@/lib/notification-prefs";
import { digestSubject } from "@/lib/notification-email.server";

describe("documento do cliente", () => {
  it("aceita CPF válido e recusa dígito errado", () => {
    expect(isValidCpf("529.982.247-25")).toBe(true);
    expect(isValidCpf("529.982.247-24")).toBe(false);
    expect(isValidCpf("111.111.111-11")).toBe(false);
  });
  it("aceita CNPJ válido e recusa dígito errado", () => {
    expect(isValidCnpj("11.222.333/0001-81")).toBe(true);
    expect(isValidCnpj("11.222.333/0001-80")).toBe(false);
  });
  it("documento é opcional", () => {
    expect(documentError("pf", "")).toBeNull();
    expect(documentError("pf", "123")).toMatch(/CPF inválido/);
  });
  it("máscara de CPF", () => {
    expect(maskCpf("52998224725")).toBe("529.982.247-25");
  });
});

describe("avisos por e-mail", () => {
  it("atribuição vai por e-mail por padrão", () => {
    expect(allowsEmail({}, "assignment")).toBe(true);
  });
  it("desligar 'Também por e-mail' bloqueia", () => {
    expect(allowsEmail({ email: false }, "assignment")).toBe(false);
  });
  it("desligar atribuições bloqueia o e-mail de atribuição", () => {
    expect(allowsEmail({ assignments: false }, "assignment")).toBe(false);
  });
  it("avisos de IA nunca viram e-mail", () => {
    expect(allowsEmail({}, "system")).toBe(false);
  });
  it("vários avisos viram um e-mail só", () => {
    const items = [1, 2, 3].map(() => ({ kind: "assignment", title: "t", body: "b", href: "/" }));
    expect(digestSubject(items)).toBe("Você tem 3 novos avisos de tarefas");
  });
});
