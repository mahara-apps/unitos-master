# Cliente com CPF + avisos de tarefas da equipe (MASTER 1.4.96)

## 1. Cliente pessoa física (CPF)

Hoje o cadastro só aceita CNPJ (novo cliente, edição rápida e aba Dados).

- Novo seletor "Tipo de cliente": **Pessoa jurídica (CNPJ)** ou **Pessoa física (CPF)**, padrão Pessoa jurídica.
- Pessoa física: campo vira "CPF" com máscara 000.000.000-00, "Razão social" vira "Nome completo" e "Nome da empresa" vira "Nome do cliente".
- Validação dos dígitos verificadores de CPF e CNPJ; aviso claro se o número estiver errado. Continua opcional.
- Lista de clientes e aba Dados mostram o documento com o rótulo certo.
- Clientes atuais continuam como Pessoa jurídica, sem perder dados.

## 2. Auditoria das notificações na Casa 8 (já feita, só leitura)

O que os dados mostram (últimos 30 dias):
- **Subtarefas funcionam:** todas as subtarefas atribuídas a outra pessoa geraram aviso (18 avisos, 5 pessoas). A última atribuição foi em 24/11 — desde então ninguém atribuiu subtarefa nova.
- **13 dos 18 avisos nunca foram abertos:** o aviso existe só no sino dentro do sistema. **Não há e-mail** de tarefa atribuída. Quem não abre o Unitos não fica sabendo. Esta é a principal causa.
- **Falha do sistema 1:** atribuir responsável na **Tarefa** do projeto (nível acima da subtarefa) não gera aviso nenhum. 11 tarefas assim no mês.
- **Comportamento esperado:** quem se atribui a si mesmo não recebe aviso (10 de 23 casos).
- Nenhum usuário desligou avisos nas preferências.

Conclusão: é principalmente do sistema (sem e-mail e sem aviso no nível Tarefa), não de configuração.

### Correções
- Aviso no sino ao atribuir responsável na **Tarefa** do projeto, com link direto para ela.
- **E-mail** "Você foi marcado em uma tarefa" (tarefa, subtarefa e menção em comentário), usando o remetente da instalação, com botão para abrir. Respeita a preferência "Atribuições"; nova opção "Também por e-mail" (ligada por padrão).
- Agrupar: várias atribuições em sequência (ex.: projeto criado por modelo) viram um e-mail só, para não lotar a caixa.
- Contador do sino com destaque e aviso de prazo também por e-mail, se a preferência estiver ligada.

## Detalhes técnicos
- `clients.person_type text default 'pj'` ('pj'|'pf') + `clients.cpf text`; helper `src/lib/br-document.ts` (máscara/validação) com testes; ajustes em `new-customer-wizard.tsx`, `basic-info-tab.tsx`, `customers.index.tsx`.
- Trigger `project_jobs_notify_assigned` espelhando `notify_task_assigned` (payload `source: 'project_job'`).
- Fila de e-mail: trigger em `notifications` (kinds assignment/mention/deadline) grava pendência; cron `/api/public/...` com `CRON_SECRET` envia agrupado por usuário a cada poucos minutos, idempotente; preferência `email_assignments` em `notification_prefs`.
- MASTER-first: delta, `delta_version.txt` = `MASTER_RELEASE_VERSION` 1.4.96, checagens novas em verify-installation, `bun run master:check`, testes. Publicação só com sua autorização.
