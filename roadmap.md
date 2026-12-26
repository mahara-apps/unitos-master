# Roadmap — substituição gradual do Asana

## Repasse Instagram ao ZapGrupos — MASTER 1.4.99
- [x] Destino trocado para zapgruposapp.lovable.app, preservando bytes, assinatura, Content-Type, identificação, tentativas e registros.
- [x] 10 testes focados passaram, incluindo endereço autorizado, falhas, tentativas e processamento local único.
- [x] Novo ensaio assinado: tentativa 1 sem resposta; tentativa 2 com HTTP 200 às 14:17:18 UTC, mesmo ID sintético e sem processamento local.
- [x] master:check PASS: 203 testes de instalação, ensaios PostgreSQL e contrato 1.4.99 sincronizado.
- [x] Publicação do MASTER 1.4.99 solicitada para https://unitos-master.lovable.app; agendamento não comprova deploy concluído.
- [ ] Confirmar deploy e receber comentário GUIA real novo para provar a campanha ponta a ponta.
- [ ] Publicar o MASTER 1.4.99 (autorizado); comentário GUIA real novo ainda será necessário para provar a campanha ponta a ponta.

- [x] Fase 0: checkpoint, credenciais e permissões do QA descartável reconciliados; suíte global 1882/1882 e master:check passaram. MASTER 1.4.63 não publicado.
- [x] Fase 1: projeção pessoal somente leitura validada com RLS e chamada HTTP real autenticada; Task/Sub-task, paginação e bloqueios de acesso conferidos. Sem alteração de telas.
- [ ] Fases 2–6: experiência diária, atribuição, calendário, colaboração e capacidade — aguardam aceite do primeiro ciclo.
- [ ] Fases 7–10: descoberta, paridade, importação e corte — aguardam exportação real do Asana e autorizações por fase.

## Manutenção segura de IA — somente texto
- [x] Remover geração de imagens, opções e health checks; preservar arquivos, leitura de imagens e embeddings.
- [x] Corrigir leituras ambíguas, catálogo, orçamento fail-closed e consumo confirmado; 55 testes dedicados passaram.
- [x] Registrar matriz de evidências e bloqueios reais em docs/AI_TEXT_MAINTENANCE.md.
- [x] MASTER 1.4.65 selado: master:check PASS; 1540/1540 testes locais/runtime passaram; compilação OK; nenhuma mudança de schema.
- [ ] Suíte global e integração financeira: bloqueadas por timeout de inspeção do QA (sem aumentar timeout ou ignorar testes); dependem da reativação do QA.
- [ ] Validar geração real dos quatro provedores e fluxos completos — depende de QA disponível, chaves válidas e crédito nas contas; sem afirmar 100% antes disso.

## Alertas financeiros de IA
- [x] Fase 1 implementada: crédito insuficiente, bloqueio por workspace/provedor e recuperação explícita por administrador.
- [x] Fase 2 implementada: faixas ajustáveis 80/95/100% do orçamento mensal e notificações transacionais idempotentes; consumo não é saldo do provedor.
- [x] MASTER 1.4.64 selado: delta, bootstrap, recovery e contrato sincronizados; master:check PASS; 1485 testes locais/runtime passaram; build OK.
- [ ] Aceite integrado e suíte global: QA pzkcchtmcqkuhhlsbwxf está INACTIVE; reativação recusada pelo Supabase (limite de projetos gratuitos ativos). Reativar o QA após liberar capacidade ou mudar seu plano, sem pausar/excluir outros projetos automaticamente.
- [ ] Publicação e atualização da Casa 8: aguardam validação integrada e autorização explícita; nenhuma instalação publicada/atualizada.

## Padrão do workspace para produção de conteúdo
- [x] Fase A — Regras de produção padrão (Configurações › Regras de produção) com exceção por cliente (MASTER 1.4.66)
- [x] Fase B — Etapas compartilhadas, prévia por cliente, exceções e aplicação transacional no MASTER 1.4.67; 1549/1549 testes locais/runtime e master:check PASS; nada publicado/atualizado.
- [ ] Fase B — Validação integrada e interação autenticada: QA sem resposta (timeout original de 12s); sessão autenticada indisponível no Supabase externo. Evidências em docs/PRODUCTION_STAGES_PHASE_B.md.
- [x] Fase C — Grupo Produção de conteúdo em Status de trabalho, mesmas etapas canônicas e conclusão por is_terminal; MASTER 1.4.68 selado, 1557/1557 testes locais/runtime, master:check PASS e build OK; nada publicado/atualizado.
- [ ] Fase C — Validação integrada e interação autenticada: bloqueadas por timeout original de 12s do QA e ausência de sessão no Supabase externo; detalhes em docs/PRODUCTION_STATUSES_PHASE_C.md.
- [x] Etapas de conteúdo e status de trabalho: padrão único do workspace, sem exceção por cliente (MASTER 1.4.71, não publicado)
- [ ] Publicar 1.4.71 e atualizar Casa 8 (aguarda autorização); depois aplicar o padrão revisando a prévia dos 5 clientes que eram exceção

## 1.4.74 (não publicado) — pauta em lotes e respostas cortadas
- [x] Pauta mensal gerada em lotes de até 15 peças; nada salvo se um lote falhar.
- [x] Limite de tamanho + detecção de resposta cortada: legendas, estratégia, plano de mídia, agentes, painel.
- [ ] Retomar só o lote que faltou em nova tentativa (hoje a nova tentativa refaz todos os lotes).
- [ ] Estratégia: refazer só a etapa cortada pedindo menos itens.
- [x] Publicação da 1.4.74 solicitada com autorização em 15/10/2026; URL do MASTER respondeu HTTP 200 (não comprova a versão publicada).
- [x] Atualizar Casa 8 para 1.4.74 — operação ed5f67b9-df76-4fbe-9c71-5c8239533877 concluída em 15/10/2026 17:39:23 UTC; publicação Git confirmada e updateValidationPassed=true; cadastro 1.4.74/up_to_date conferido às 17:40 UTC.
- [ ] Repetir a geração das 62 peças e conferir o resultado na Casa 8 — autorizado; atualização confirmada, mas acesso direto à pauta redireciona a /login?next=%2Fmonthly-plan. Supabase externo sem sessão autenticada disponível; nenhuma geração disparada.

## Casa 8 — pauta lote 2 + chaves de IA (MASTER 1.4.75)
- [x] Pauta: recuperar lote recusado por formato (dia/hora ausentes) e repetir 1x
- [x] Histórico de chaves de IA (entrada/troca/saída + painel) em Auditoria
- [x] Painel de conexões com escrita por provedor (sem apagar outro)
- [x] Confirmação ao remover chave
- [ ] Publicar 1.4.75 e atualizar Casa 8 — aguarda autorização
- [ ] Casa 8 recadastrar chaves Gemini/Anthropic — depende do cliente

## Ajustes da equipe (menos cliques) — plano aprovado
- [x] 3. Renomear tarefas e sub-tarefas
- [x] 7. Voltar para a origem + atalhos tarefa/pauta/peça
- [x] 1. Sub-tasks expansíveis na lista de Tarefas
- [x] 4. Pauta em "Todos os clientes" com seletor de cliente
- [x] 5. Conteúdo em "Todos os clientes" igual à visão por cliente + Novo conteúdo
- [x] 2. Projetos em Kanban
- [x] 6. Bloco "Capa" no roteiro do Reels
- [ ] Conferir as telas logado e publicar o MASTER 1.4.82 — aguarda autorização; a prévia não tem sessão automática (Supabase externo).
- [x] P2. Peça: "Ir para a tarefa" e "Ir para a pauta"
- [x] P3. Ações rápidas nos cartões (Kanban de Conteúdo e de Projetos)
- [x] P4. Task/peça por cima com link compartilhável (?task=/?post=)
- [x] P5. Voltar restaura rolagem
- [ ] P6. Conferência logado e publicação (aguarda autorização)

## IA — pendências da auditoria 1.4.91 (MASTER 1.4.92, não publicado)
- [x] Pauta expressa e legenda da peça expressa em segundo plano; "Refazer tema" sem espera longa (1 tentativa por provedor).
- [x] Limite de tamanho no chat do Brain, Copiloto, insights do Brain e teste de agentes; aviso quando a resposta é cortada.
- [x] Resposta em inglês refeita uma vez: Copiloto, Brain, agentes, legendas, pauta, plano de mídia, resumo do painel e teste de agentes.
- [x] Teste automático de chaves: falhas também entram no consumo e o mesmo modelo não é testado duas vezes na rodada.
- [ ] Publicar 1.4.92 e atualizar instalações — aguarda autorização explícita.
- [ ] Geração real nas instalações (pauta/peça expressa) — não testada; depende de sessão e chaves reais.

## Acesso a clientes na Equipe (MASTER 1.4.95)
- [x] Textos do papel Manager alinhados à regra real (só clientes liberados)
- [x] Bloco "Clientes que atende" (Todos — inclui futuros / Selecionar) em convidar, vincular, adicionar usuário e editar membro
- [x] RPC set_member_clients + brand_members.all_clients + aplicação no aceite do convite; ensaio local PASS
- [x] Contagem de clientes na lista da Equipe; 1575 testes unitários e master:check PASS (1.4.95)
- [ ] Conferir as telas logado e publicar 1.4.95 + "Atualizar" na Casa 8 — aguarda autorização; prévia sem sessão automática (Supabase externo)

## Cliente CPF + avisos por e-mail (MASTER 1.4.96)
- [x] Tipo de cliente PJ/PF com CPF validado
- [x] Aviso ao atribuir Task do projeto
- [x] E-mail agrupado de atribuição/menção/prazo + preferência "Também por e-mail"
- [x] Pacote MASTER 1.4.96 + verify 101 + master:check
- [ ] Publicar e autorizar "Atualizar" na Casa 8 (aguarda autorização)

## 1.4.97 — login pelo link do e-mail
- [x] Corrigir logout logo após login vindo de link
- [ ] Publicar e autorizar "Atualizar" na Casa 8 (aguarda autorização)
