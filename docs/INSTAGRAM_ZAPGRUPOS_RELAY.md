# Repasse Instagram ao ZapGrupos — MASTER 1.4.99

## Escopo autorizado

- Conta: `17841432657589011` (@orlandosemsegredos).
- Destino fixo: `https://zapgruposapp.lovable.app/api/public/instagram`.
- Callback Meta, verificação GET, chaves e processamento local preservados.
- Validação HMAC sobre bytes originais antes de qualquer distribuição.
- POST com bytes originais, `X-Hub-Signature-256`, Content-Type original e `X-ZapGrupos-Ingress: unitos-relay`. Sem cookies, tokens ou autorização adicional.
- Não há chamada para envio de DM neste repasse.

## Falhas e tentativas

Até três tentativas de 1,5 segundo cada, somente no destino, em falha de transporte, HTTP 429 ou 5xx. Outros HTTP não bem-sucedidos encerram a tentativa. Redirecionamentos não são seguidos. Cada tentativa registra destino, HTTP (null se não houve resposta), horário UTC, comentário e resultado. Logs de servidor sempre existem; quando a conexão local resolve o workspace, os mesmos resultados entram em `system_events` como `webhook.zapgrupos.relay`.

O HTTP 200 retornado à Meta confirma recebimento local, não sucesso no ZapGrupos. Uma falha no destino permanece registrada como erro; não provoca reexecução local. Não há fila durável nem promessa de recuperação após as três tentativas.

Lotes contendo outras contas não são enviados a este terceiro: a assinatura abrange o corpo inteiro, e reserializar violaria o contrato. O bloqueio fica registrado como `mixed_accounts_not_authorized`; o processamento local continua. Cópias já encaminhadas são ignoradas pelo repasse para evitar ciclos.

## Evidências de 26/12/2026 — MASTER 1.4.99, novo destino

- 10 testes focados passaram, incluindo a exigência literal do novo endereço e a preservação de todo o contrato anterior.
- Comentário **sintético**, sem palavra GUIA e sem processamento local: `unitos-relay-test-1798294636902`, texto `UNITOS_RELAY_TEST_NO_CAMPAIGN`.
- Tentativa 1 em **2026-12-26T14:17:16.910Z**: falha de transporte, sem resposta HTTP. Tentativa 2 em **2026-12-26T14:17:18.420Z**: **HTTP 200** do novo destino. A assinatura foi validada antes do envio e os mesmos bytes foram preservados nas duas tentativas.
- A resposta 200 comprova aceite HTTP do ensaio, não a execução da campanha nem deduplicação interna após uma resposta perdida.
- Delta regenerado sem alteração de banco: SHA-256 `d29a7b31547e1b59db705063404c5ce9ff11ad83e821efe857bf00dfaa140b49`; versão anunciada `1.4.99`.
- `master:check` PASS: 203 testes de instalação, ensaios PostgreSQL isolados e compatibilidade final; nenhum teste ignorado ou timeout aumentado.

## Evidências de 26/12/2026 — MASTER 1.4.98, destino anterior

- 22 testes passaram: distribuição da conta reconhecida, ausência/erro de lookup, preservação binária, assinatura inválida, HTTP 503→204, 401 definitivo, três falhas de transporte/timeout/429, processamento local único, lotes vazios/outras contas, ausência de Content-Type e proteção de ciclos.
- Ensaio com assinatura HMAC usando a chave existente, sem exposição da chave e sem alteração de credenciais.
- Comentário **sintético**, não um comentário real da Meta: `unitos-relay-test-1798290261985`, texto `UNITOS_RELAY_TEST_NO_CAMPAIGN` (sem palavra GUIA).
- Destino respondeu **HTTP 200** na primeira tentativa, iniciada em **2026-12-26T13:04:21.989Z**. Assinatura validada antes do envio; nenhuma reserialização após assinatura.
- Revisão independente: zero achados críticos/altos.
- Callback em execução no servidor local rejeitou assinatura inválida com HTTP 401; compilação sem erros.
- `master:check` PASS: 203 testes de instalação, ensaios PostgreSQL isolados e verificação final de compatibilidade. Foi necessário usar o diretório completo dos binários PostgreSQL no PATH; nenhum teste foi alterado, ignorado ou teve timeout aumentado.
- Versão sincronizada: `1.4.98`; SHA-256 do delta: `d29a7b31547e1b59db705063404c5ce9ff11ad83e821efe857bf00dfaa140b49` (sem alteração de banco nesta correção).

## O que exige comentário real novo após publicação

Um novo comentário GUIA deve comprovar a entrega real da Meta ao callback publicado, o log `webhook.zapgrupos.relay` com ID real e HTTP do destino, e o evento/campanha no ZapGrupos. HTTP 200 do ensaio não comprova disparo da campanha nem envio/recebimento de DM pelo ZapGrupos. Não foi verificado o histórico interno do ZapGrupos nem se ele deduplica eventos em caso de perda de resposta HTTP.

Publicação do MASTER 1.4.99 autorizada e solicitada em 26/12/2026 para `https://unitos-master.lovable.app`; o agendamento não comprova a conclusão do deploy.