/** Documento do cliente: CNPJ (pessoa jurídica) ou CPF (pessoa física). */
export type PersonType = "pj" | "pf";

export const PERSON_TYPE_LABEL: Record<PersonType, string> = {
  pj: "Pessoa jurídica (CNPJ)",
  pf: "Pessoa física (CPF)",
};

export function onlyDigits(v: string | null | undefined): string {
  return (v ?? "").replace(/\D/g, "");
}

export function maskCnpj(value: string): string {
  const d = onlyDigits(value).slice(0, 14);
  return d
    .replace(/^(\d{2})(\d)/, "$1.$2")
    .replace(/^(\d{2})\.(\d{3})(\d)/, "$1.$2.$3")
    .replace(/(\d{2})\.(\d{3})\.(\d{3})(\d)/, "$1.$2.$3/$4")
    .replace(/(\d{2})\.(\d{3})\.(\d{3})\/(\d{4})(\d)/, "$1.$2.$3/$4-$5");
}

export function maskCpf(value: string): string {
  const d = onlyDigits(value).slice(0, 11);
  return d
    .replace(/^(\d{3})(\d)/, "$1.$2")
    .replace(/^(\d{3})\.(\d{3})(\d)/, "$1.$2.$3")
    .replace(/(\d{3})\.(\d{3})\.(\d{3})(\d)/, "$1.$2.$3-$4");
}

export function maskDocument(type: PersonType, value: string): string {
  return type === "pf" ? maskCpf(value) : maskCnpj(value);
}

export function isValidCpf(value: string): boolean {
  const d = onlyDigits(value);
  if (d.length !== 11 || /^(\d)\1{10}$/.test(d)) return false;
  const calc = (len: number) => {
    let sum = 0;
    for (let i = 0; i < len; i++) sum += Number(d[i]) * (len + 1 - i);
    const r = (sum * 10) % 11;
    return r === 10 ? 0 : r;
  };
  return calc(9) === Number(d[9]) && calc(10) === Number(d[10]);
}

export function isValidCnpj(value: string): boolean {
  const d = onlyDigits(value);
  if (d.length !== 14 || /^(\d)\1{13}$/.test(d)) return false;
  const calc = (len: number) => {
    const weights = len === 12 ? [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2] : [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    const sum = weights.reduce((acc, w, i) => acc + Number(d[i]) * w, 0);
    const r = sum % 11;
    return r < 2 ? 0 : 11 - r;
  };
  return calc(12) === Number(d[12]) && calc(13) === Number(d[13]);
}

/** Vazio é aceito (campo opcional). Retorna mensagem de erro ou null. */
export function documentError(type: PersonType, value: string | null | undefined): string | null {
  if (!onlyDigits(value)) return null;
  if (type === "pf") return isValidCpf(value ?? "") ? null : "CPF inválido. Confira os 11 números.";
  return isValidCnpj(value ?? "") ? null : "CNPJ inválido. Confira os 14 números.";
}

export function normalizePersonType(v: unknown): PersonType {
  return v === "pf" ? "pf" : "pj";
}

/** Rótulo + valor do documento para exibição. */
export function clientDocument(c: { person_type?: string | null; cnpj?: string | null; cpf?: string | null }): {
  label: "CPF" | "CNPJ";
  value: string | null;
} {
  const type = normalizePersonType(c.person_type);
  return type === "pf" ? { label: "CPF", value: c.cpf ?? null } : { label: "CNPJ", value: c.cnpj ?? null };
}
