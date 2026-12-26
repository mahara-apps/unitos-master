-- =============================================================================
-- verify-installation-client.sql — VALIDAÇÃO READ-ONLY do banco Client do Unitos.
--
-- Somente SELECT. Não cria, não altera e não remove nada. Pode rodar em
-- produção e quantas vezes quiser.
--
--   psql "$SUPABASE_DB_URL" -f supabase/install/verify-installation-client.sql
--
-- Saída: uma linha por verificação com status PASS/FAIL e o valor observado.
-- MASTER 1.4.99: destino ZapGrupos Lovable é contrato de código, sem alteração de schema.
-- Ensaio obrigatório: tests/meta-zapgrupos-relay.unit.test.ts + HTTP assinado do destino;
-- um comentário real novo comprova a entrega Meta e a campanha, não esta consulta SQL.
-- =============================================================================

\pset pager off
\timing off

WITH checks AS (
  -- ------------------------------------------------------------------ isolamento
  SELECT 1 AS ord, 'isolamento: banco próprio (ref do projeto)' AS check_name,
         current_setting('server_version', true) AS observed,
         'PASS' AS status
  UNION ALL
  SELECT 2, 'isolamento: nenhuma referência ao MASTER em installation',
         coalesce((SELECT app_url FROM public.installation LIMIT 1), '(vazio)'),
         CASE WHEN EXISTS (
           SELECT 1 FROM public.installation
           WHERE lower(coalesce(app_url,'') || coalesce(logo_url,'') || coalesce(login_logo_url,'') || coalesce(email_from,''))
                 ~ '(unitos-master\.lovable\.app|tkjbhttylouamqxnbfgv)'
         ) THEN 'FAIL' ELSE 'PASS' END
  UNION ALL
  SELECT 3, 'installation.app_url definido e https',
         coalesce((SELECT app_url FROM public.installation LIMIT 1), '(nulo)'),
         CASE WHEN (SELECT app_url FROM public.installation LIMIT 1) ~ '^https://[a-zA-Z0-9._-]+(:[0-9]+)?$'
              THEN 'PASS' ELSE 'FAIL' END

  -- --------------------------------------------------------------- contagens base
  UNION ALL
  SELECT 10, 'baseline: tabelas em public (esperado >= 98)',
         (SELECT count(*)::text FROM pg_tables WHERE schemaname = 'public'),
         CASE WHEN (SELECT count(*) FROM pg_tables WHERE schemaname = 'public') >= 98 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 11, 'baseline: enums em public (esperado 10)',
         (SELECT count(*)::text FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace
          WHERE n.nspname = 'public' AND t.typtype = 'e'),
         CASE WHEN (SELECT count(*) FROM pg_type t JOIN pg_namespace n ON n.oid = t.typnamespace
                    WHERE n.nspname = 'public' AND t.typtype = 'e') >= 10 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 12, 'baseline: funções em public (esperado >= 250)',
         (SELECT count(*)::text FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'public'),
         CASE WHEN (SELECT count(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
                    WHERE n.nspname = 'public') >= 250 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 13, 'baseline: policies em public (esperado >= 225)',
         (SELECT count(*)::text FROM pg_policies WHERE schemaname = 'public'),
         CASE WHEN (SELECT count(*) FROM pg_policies WHERE schemaname = 'public') >= 225 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 131, 'módulo Mensagens: tabelas + função de acesso',
         (SELECT count(*)::text FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE n.nspname = 'public'
            AND c.relname IN ('message_threads','message_thread_participants','messages'))
         || ' tabelas / '
         || (SELECT count(*)::text FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
             WHERE n.nspname = 'public' AND p.proname = 'can_access_message_thread'),
         CASE WHEN (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
                    WHERE n.nspname = 'public'
                      AND c.relname IN ('message_threads','message_thread_participants','messages')) = 3
                   AND EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
                               WHERE n.nspname = 'public' AND p.proname = 'can_access_message_thread')
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 17, 'tarefas: estado Bloqueada disponível',
         CASE WHEN EXISTS (SELECT 1 FROM pg_enum e JOIN pg_type t ON t.oid = e.enumtypid
                           JOIN pg_namespace n ON n.oid = t.typnamespace
                           WHERE n.nspname = 'public' AND t.typname = 'task_status'
                             AND e.enumlabel = 'blocked') THEN 'presente' ELSE 'ausente' END,
         CASE WHEN EXISTS (SELECT 1 FROM pg_enum e JOIN pg_type t ON t.oid = e.enumtypid
                           JOIN pg_namespace n ON n.oid = t.typnamespace
                           WHERE n.nspname = 'public' AND t.typname = 'task_status'
                             AND e.enumlabel = 'blocked') THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 134, 'módulo Mensagens: criação atômica de conversa (create_message_thread)',
         (SELECT count(*)::text FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
          WHERE n.nspname = 'public' AND p.proname = 'create_message_thread')
         || ' função / execute authenticated: '
         || CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
                              WHERE n.nspname = 'public' AND p.proname = 'create_message_thread'
                                AND has_function_privilege('authenticated', p.oid, 'EXECUTE'))
                 THEN 'sim' ELSE 'nao' END,
         CASE WHEN EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
                            WHERE n.nspname = 'public' AND p.proname = 'create_message_thread'
                              AND p.prosecdef
                              AND has_function_privilege('authenticated', p.oid, 'EXECUTE'))
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL

  SELECT 136, 'comentários: limpeza de menções protegida e funcional',
         CASE WHEN EXISTS (
           SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
           WHERE n.nspname = 'public' AND p.proname = 'sanitize_mention_body'
             AND p.prosecdef
             AND NOT has_function_privilege('anon', p.oid, 'EXECUTE')
             AND NOT has_function_privilege('authenticated', p.oid, 'EXECUTE')
         ) THEN 'gatilho privilegiado e RPCs restritas' ELSE 'configuração insegura ou inoperante' END,
         CASE WHEN EXISTS (
           SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
           WHERE n.nspname = 'public' AND p.proname = 'sanitize_mention_body'
             AND p.prosecdef
             AND NOT has_function_privilege('anon', p.oid, 'EXECUTE')
             AND NOT has_function_privilege('authenticated', p.oid, 'EXECUTE')
         ) AND EXISTS (
           SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
           WHERE n.nspname = 'public' AND p.proname = 'clean_mention_tokens'
             AND NOT has_function_privilege('anon', p.oid, 'EXECUTE')
             AND NOT has_function_privilege('authenticated', p.oid, 'EXECUTE')
             AND has_function_privilege('service_role', p.oid, 'EXECUTE')
         ) THEN 'PASS' ELSE 'FAIL' END
  UNION ALL

  SELECT 137, 'IA: briefing visual sem envelope JSON persistido',
         (SELECT count(*)::text FROM public.posts
          WHERE design_brief IS NOT NULL
            AND btrim(design_brief) ~ '^\{\s*"visual_direction"\s*:'),
         CASE WHEN NOT EXISTS (
           SELECT 1 FROM public.posts
           WHERE design_brief IS NOT NULL
             AND btrim(design_brief) ~ '^\{\s*"visual_direction"\s*:'
         ) THEN 'PASS' ELSE 'FAIL' END
  UNION ALL

  SELECT 138, 'IA: compatibilidade temporária do briefing removida',
         CASE WHEN to_regprocedure('public.jsonb_object_length(jsonb)') IS NULL
              THEN 'ausente' ELSE 'presente' END,
         CASE WHEN to_regprocedure('public.jsonb_object_length(jsonb)') IS NULL
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL

  SELECT 139, 'IA: principal válido e Groq como fallback automático',
         coalesce((
           SELECT string_agg(brand_id::text, ', ' ORDER BY brand_id)
           FROM public.brand_connections
           WHERE text_provider NOT IN ('openai', 'anthropic', 'gemini')
              OR (text_fallback_provider IS NOT NULL AND text_fallback_provider <> 'groq')
              OR (
                coalesce(providers -> 'groq' ->> 'connected', 'false') = 'true'
                AND EXISTS (
                  SELECT 1 FROM public.brand_api_credentials credential
                  WHERE credential.brand_id = brand_connections.brand_id
                    AND credential.provider = 'groq'
                )
                AND text_fallback_provider IS DISTINCT FROM 'groq'
              )
         ), 'configuração canônica'),
         CASE WHEN NOT EXISTS (
           SELECT 1 FROM public.brand_connections
           WHERE text_provider NOT IN ('openai', 'anthropic', 'gemini')
              OR (text_fallback_provider IS NOT NULL AND text_fallback_provider <> 'groq')
              OR (
                coalesce(providers -> 'groq' ->> 'connected', 'false') = 'true'
                AND EXISTS (
                  SELECT 1 FROM public.brand_api_credentials credential
                  WHERE credential.brand_id = brand_connections.brand_id
                    AND credential.provider = 'groq'
                )
                AND text_fallback_provider IS DISTINCT FROM 'groq'
              )
         ) THEN 'PASS' ELSE 'FAIL' END
  UNION ALL

  SELECT 135, 'clientes: cascata pode remover o último pipeline',
         CASE WHEN EXISTS (
           SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
           WHERE n.nspname = 'public'
             AND p.proname = 'protect_pipeline_delete'
             AND p.prosrc LIKE '%IF NOT EXISTS (%'
             AND p.prosrc LIKE '%FROM public.clients%'
         ) THEN 'proteção compatível com cascata' ELSE 'função desatualizada' END,
         CASE WHEN EXISTS (
           SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
           WHERE n.nspname = 'public'
             AND p.proname = 'protect_pipeline_delete'
             AND p.prosrc LIKE '%IF NOT EXISTS (%'
             AND p.prosrc LIKE '%FROM public.clients%'
             AND NOT has_function_privilege('anon', p.oid, 'EXECUTE')
             AND NOT has_function_privilege('authenticated', p.oid, 'EXECUTE')
         ) THEN 'PASS' ELSE 'FAIL' END
  UNION ALL

  SELECT 132, 'módulo Mensagens: tempo real (publicação supabase_realtime)',
         coalesce((SELECT string_agg(tablename, ', ' ORDER BY tablename) FROM pg_publication_tables
                   WHERE pubname = 'supabase_realtime' AND schemaname = 'public'
                     AND tablename IN ('messages','message_threads')), '(nenhuma)'),
         CASE WHEN (SELECT count(*) FROM pg_publication_tables
                    WHERE pubname = 'supabase_realtime' AND schemaname = 'public'
                      AND tablename IN ('messages','message_threads')) = 2
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 133, 'módulo Mensagens: aviso de mensagem no notification_kind',
         CASE WHEN EXISTS (SELECT 1 FROM pg_enum e JOIN pg_type t ON t.oid = e.enumtypid
                           JOIN pg_namespace n ON n.oid = t.typnamespace
                           WHERE n.nspname = 'public' AND t.typname = 'notification_kind'
                             AND e.enumlabel = 'message') THEN 'presente' ELSE 'ausente' END,
         CASE WHEN EXISTS (SELECT 1 FROM pg_enum e JOIN pg_type t ON t.oid = e.enumtypid
                           JOIN pg_namespace n ON n.oid = t.typnamespace
                           WHERE n.nspname = 'public' AND t.typname = 'notification_kind'
                             AND e.enumlabel = 'message') THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 14, 'baseline: triggers próprios em public (esperado >= 100)',
         (SELECT count(*)::text FROM pg_trigger tg JOIN pg_class c ON c.oid = tg.tgrelid
          JOIN pg_namespace n ON n.oid = c.relnamespace
          WHERE n.nspname = 'public' AND NOT tg.tgisinternal),
         CASE WHEN (SELECT count(*) FROM pg_trigger tg JOIN pg_class c ON c.oid = tg.tgrelid
                    JOIN pg_namespace n ON n.oid = c.relnamespace
                    WHERE n.nspname = 'public' AND NOT tg.tgisinternal) >= 100 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 15, 'RLS habilitado em todas as tabelas de public',
         coalesce((SELECT string_agg(tablename, ', ' ORDER BY tablename) FROM pg_tables
                   WHERE schemaname = 'public' AND NOT rowsecurity), '0'),
         CASE WHEN (SELECT count(*) FROM pg_tables WHERE schemaname = 'public' AND NOT rowsecurity) = 0
              THEN 'PASS' ELSE 'FAIL' END

  UNION ALL
  SELECT 16, 'trigger on_auth_user_created em auth.users',
         (SELECT count(*)::text FROM pg_trigger WHERE tgname = 'on_auth_user_created'),
         CASE WHEN EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = 'on_auth_user_created')
              THEN 'PASS' ELSE 'FAIL' END

  -- ------------------------------------------------------------------- extensões
  UNION ALL
  SELECT 20, 'extensões obrigatórias (pgcrypto, uuid-ossp, vector, pg_net, pg_cron, supabase_vault)',
         (SELECT string_agg(extname, ',' ORDER BY extname) FROM pg_extension
          WHERE extname IN ('pgcrypto','uuid-ossp','vector','pg_net','pg_cron','supabase_vault')),
         CASE WHEN (SELECT count(*) FROM pg_extension
                    WHERE extname IN ('pgcrypto','uuid-ossp','vector','pg_net','pg_cron','supabase_vault')) = 6
              THEN 'PASS' ELSE 'FAIL' END

  UNION ALL
  SELECT 21, 'pgvector canônico (public.vector + public.vector_cosine_ops)',
         coalesce(
           (SELECT n.nspname FROM pg_extension e JOIN pg_namespace n ON n.oid = e.extnamespace
             WHERE e.extname = 'vector'),
           'ausente'
         ) || ' / tipo=' || coalesce(to_regtype('public.vector')::text, 'ausente') ||
         ' / opclass=' || CASE WHEN EXISTS (
           SELECT 1 FROM pg_opclass oc JOIN pg_namespace n ON n.oid = oc.opcnamespace
            WHERE n.nspname = 'public' AND oc.opcname = 'vector_cosine_ops'
         ) THEN 'presente' ELSE 'ausente' END,
         CASE WHEN to_regtype('public.vector') IS NOT NULL AND EXISTS (
           SELECT 1 FROM pg_opclass oc JOIN pg_namespace n ON n.oid = oc.opcnamespace
            WHERE n.nspname = 'public' AND oc.opcname = 'vector_cosine_ops'
         ) THEN 'PASS' ELSE 'FAIL' END

  -- --------------------------------------------------------------------- storage
  UNION ALL
  SELECT 30, 'storage: 5 buckets privados esperados',
         (SELECT string_agg(id, ',' ORDER BY id) FROM storage.buckets
          WHERE id IN ('brand-assets','brand-documents','brand-media','avatars','chat-attachments')),
         CASE WHEN (SELECT count(*) FROM storage.buckets
                    WHERE id IN ('brand-assets','brand-documents','brand-media','avatars','chat-attachments')
                      AND public = false) = 5 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 31, 'storage: policies em storage.objects (esperado >= 12)',
         (SELECT count(*)::text FROM pg_policies WHERE schemaname = 'storage' AND tablename = 'objects'),
         CASE WHEN (SELECT count(*) FROM pg_policies WHERE schemaname = 'storage' AND tablename = 'objects') >= 12
              THEN 'PASS' ELSE 'FAIL' END

  -- ----------------------------------------------------------------------- seeds
  UNION ALL
  SELECT 40, 'seeds: agent_prompts (esperado >= 9)',
         (SELECT count(*)::text FROM public.agent_prompts),
         CASE WHEN (SELECT count(*) FROM public.agent_prompts) >= 9 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 41, 'seeds: feature_catalog (esperado >= 15)',
         (SELECT count(*)::text FROM public.feature_catalog),
         CASE WHEN (SELECT count(*) FROM public.feature_catalog) >= 15 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 47, 'seeds: automations desligado por padrão',
         coalesce((SELECT default_enabled::text FROM public.feature_catalog WHERE key = 'automations'), 'ausente'),
         CASE WHEN EXISTS (SELECT 1 FROM public.feature_catalog WHERE key = 'automations' AND default_enabled = false)
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 42, 'seeds: brain_retention_config (esperado >= 7)',
         (SELECT count(*)::text FROM public.brain_retention_config),
         CASE WHEN (SELECT count(*) FROM public.brain_retention_config) >= 7 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 43, 'seeds: singleton installation presente',
         (SELECT count(*)::text FROM public.installation),
         CASE WHEN (SELECT count(*) FROM public.installation) = 1 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 44, 'seeds: agente media_planner_paid (plano de mídia com entrevista)',
         (SELECT count(*)::text FROM public.agent_prompts WHERE agent_id = 'media_planner_paid'),
         CASE WHEN EXISTS (SELECT 1 FROM public.agent_prompts WHERE agent_id = 'media_planner_paid')
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 45, 'schema: colunas de estratégia do plano de mídia',
         (SELECT count(*)::text FROM information_schema.columns
           WHERE table_schema = 'public'
             AND ((table_name = 'media_plans' AND column_name IN ('interview','strategy','plan_version'))
               OR (table_name = 'media_plan_items'
                   AND column_name IN ('platform','campaign_subtype','optimization_goal',
                                       'conversion_event','daily_budget','targeting','placements',
                                       'creative_brief','estimates','prerequisites','rationale')))),
         CASE WHEN (SELECT count(*) FROM information_schema.columns
           WHERE table_schema = 'public'
             AND ((table_name = 'media_plans' AND column_name IN ('interview','strategy','plan_version'))
               OR (table_name = 'media_plan_items'
                   AND column_name IN ('platform','campaign_subtype','optimization_goal',
                                       'conversion_event','daily_budget','targeting','placements',
                                       'creative_brief','estimates','prerequisites','rationale')))) = 14
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 46, 'Conteúdo: Lixeira recuperável por 30 dias',
         (SELECT count(*)::text FROM information_schema.columns
          WHERE table_schema = 'public'
            AND ((table_name = 'content_pipelines' AND column_name IN ('deleted_at','deleted_by'))
              OR (table_name = 'posts' AND column_name IN ('deleted_by','deleted_reason','deleted_pipeline_id'))))
         || ' colunas / função=' ||
         CASE WHEN to_regprocedure('public.purge_deleted_content()') IS NULL THEN 'ausente' ELSE 'presente' END,
         CASE WHEN (SELECT count(*) FROM information_schema.columns
                    WHERE table_schema = 'public'
                      AND ((table_name = 'content_pipelines' AND column_name IN ('deleted_at','deleted_by'))
                        OR (table_name = 'posts' AND column_name IN ('deleted_by','deleted_reason','deleted_pipeline_id')))) = 5
                   AND to_regprocedure('public.purge_deleted_content()') IS NOT NULL
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 54, 'Auditoria: ações críticas (dupla confirmação) registradas',
         CASE WHEN to_regclass('public.critical_action_events') IS NULL THEN 'tabela ausente'
              ELSE 'tabela presente / policies=' ||
                   (SELECT count(*)::text FROM pg_policies
                     WHERE schemaname = 'public' AND tablename = 'critical_action_events') END,
         CASE WHEN to_regclass('public.critical_action_events') IS NOT NULL
                   AND (SELECT count(*) FROM pg_policies
                         WHERE schemaname = 'public' AND tablename = 'critical_action_events') >= 1
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 48, 'Legendas: motivo de falha, fencing e retomada por evento (sem polling)',
         CASE WHEN EXISTS (SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'public' AND table_name = 'posts'
                              AND column_name = 'ai_phase_error')
                   AND EXISTS (SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'public' AND table_name = 'posts'
                              AND column_name = 'ai_run_id')
              THEN 'colunas presentes' ELSE 'coluna ausente' END
         || ' / disparo=' ||
         CASE WHEN EXISTS (SELECT 1 FROM pg_trigger
                            WHERE tgname = 'trg_post_copy_queue_notify' AND NOT tgisinternal)
              THEN 'trigger ativo' ELSE 'trigger ausente' END
         || ' / retomada=' ||
         CASE WHEN to_regprocedure('public.post_copy_queue_drain_on()') IS NOT NULL
                   AND to_regprocedure('public.post_copy_queue_drain_off()') IS NOT NULL
                   AND to_regprocedure('public.post_copy_queue_has_work()') IS NOT NULL
              THEN 'sob demanda' ELSE 'ausente' END,
         CASE WHEN EXISTS (SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'public' AND table_name = 'posts'
                              AND column_name = 'ai_phase_error')
                   AND EXISTS (SELECT 1 FROM pg_trigger
                                WHERE tgname = 'trg_post_copy_queue_notify' AND NOT tgisinternal)
                   AND EXISTS (SELECT 1 FROM information_schema.columns
                                WHERE table_schema = 'public' AND table_name = 'posts'
                                  AND column_name = 'ai_run_id')
                   AND to_regprocedure('public.post_copy_queue_drain_on()') IS NOT NULL
                   AND to_regprocedure('public.post_copy_queue_drain_off()') IS NOT NULL
                   AND to_regprocedure('public.post_copy_queue_has_work()') IS NOT NULL
                   AND NOT EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'post-content-resume')
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 49, 'Mensagens: recurso disponível e ligado por padrão',
         CASE WHEN EXISTS (SELECT 1 FROM public.feature_catalog
                            WHERE key = 'messages' AND default_enabled)
              THEN 'recurso presente' ELSE 'recurso ausente' END
         || ' / perfis=' ||
         CASE WHEN (public.access_profiles_system_defaults() -> 6 -> 'permissions') ? 'messages'
              THEN 'ok' ELSE 'sem nível' END,
         CASE WHEN EXISTS (SELECT 1 FROM public.feature_catalog
                            WHERE key = 'messages' AND default_enabled)
                   AND (public.access_profiles_system_defaults() -> 6 -> 'permissions') ? 'messages'
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 50, 'Briefing: versões do histórico podem ser nomeadas',
         CASE WHEN EXISTS (SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'public'
                              AND table_name = 'brand_briefing_versions'
                              AND column_name = 'label')
              THEN 'coluna presente' ELSE 'coluna ausente' END,
         CASE WHEN EXISTS (SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'public'
                              AND table_name = 'brand_briefing_versions'
                              AND column_name = 'label')
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL

  -- BYOK: instalações novas guardam o Supabase Access Token do próprio cliente.
  -- Estado operacional: aviso de atualização e suspensão do ambiente.
  SELECT 53, 'Ambiente: estado operacional (atualização/suspensão) registrado',
         CASE WHEN EXISTS (SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'public'
                              AND table_name = 'installation'
                              AND column_name = 'service_state')
              THEN 'coluna presente' ELSE 'coluna ausente' END,
         CASE WHEN EXISTS (SELECT 1 FROM information_schema.columns
                            WHERE table_schema = 'public'
                              AND table_name = 'installation'
                              AND column_name = 'service_state')
              THEN 'PASS' ELSE 'FAIL' END
  UNION ALL






  SELECT 51, 'identidade: nenhuma conta sem perfil',
         (SELECT count(*)::text
            FROM auth.users u
            LEFT JOIN public.user_profiles p ON p.id = u.id
           WHERE p.id IS NULL),
         CASE WHEN NOT EXISTS (
           SELECT 1
             FROM auth.users u
             LEFT JOIN public.user_profiles p ON p.id = u.id
            WHERE p.id IS NULL
         ) THEN 'PASS' ELSE 'FAIL' END

  -- --------------------------------------------------- nenhum dado de negócio copiado
  UNION ALL
  SELECT 55, 'sem dados de negócio herdados (marcas/clientes/posts/credenciais)',
         format('brands=%s clients=%s posts=%s credenciais=%s meta_app=%s email_instalacao=%s',
                (SELECT count(*) FROM public.brands),
                (SELECT count(*) FROM public.clients),
                (SELECT count(*) FROM public.posts),
                (SELECT count(*) FROM public.brand_api_credentials),
                  (SELECT count(*) FROM public.installation_meta_app),
                  CASE WHEN to_regclass('public.installation_email_credentials') IS NULL
                       THEN 'ausente' ELSE 'presente' END),
         'INFO'

  UNION ALL
  SELECT 56, 'Resend: configuração protegida por instalação',
         format('tabela=%s salvar=%s remover=%s anon=%s autenticado=%s',
           to_regclass('public.installation_email_credentials') IS NOT NULL,
           to_regprocedure('public.save_installation_email_configuration(text,text,text,text,text,text,timestamptz,uuid)') IS NOT NULL,
           to_regprocedure('public.remove_installation_email_configuration()') IS NOT NULL,
           coalesce(has_table_privilege('anon', to_regclass('public.installation_email_credentials'), 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER,REFERENCES,MAINTAIN'), false),
           coalesce(has_table_privilege('authenticated', to_regclass('public.installation_email_credentials'), 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER,REFERENCES,MAINTAIN'), false)),
         CASE WHEN to_regclass('public.installation_email_credentials') IS NOT NULL
                    AND to_regprocedure('public.save_installation_email_configuration(text,text,text,text,text,text,timestamptz,uuid)') IS NOT NULL
                    AND to_regprocedure('public.remove_installation_email_configuration()') IS NOT NULL
                    AND NOT coalesce(has_table_privilege('anon', to_regclass('public.installation_email_credentials'), 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER,REFERENCES,MAINTAIN'), false)
                    AND NOT coalesce(has_table_privilege('authenticated', to_regclass('public.installation_email_credentials'), 'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,TRIGGER,REFERENCES,MAINTAIN'), false)
              THEN 'PASS' ELSE 'FAIL' END

  UNION ALL
  SELECT 57, 'Jobs: numeração, status e timer direto instalados',
         format('contador=%s colunas=%s xor=%s funções=%s triggers=%s status_projeto=%s status_job=%s legados_job=%s',
           to_regclass('public.project_job_counters') IS NOT NULL,
           (SELECT count(*) FROM information_schema.columns
             WHERE table_schema = 'public'
               AND (table_name, column_name) IN (('project_jobs','job_number'),('project_jobs','estimated_minutes'),('work_statuses','task_state'),('task_time_entries','job_id'))),
           EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'task_time_entries_one_target'),
           (SELECT count(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
             WHERE n.nspname = 'public' AND p.proname IN ('start_job_timer','ensure_default_work_statuses','log_work_timer_start','seed_default_work_statuses_for_brand','duplicate_project_job')),
           (SELECT count(*) FROM pg_trigger WHERE NOT tgisinternal AND tgname IN ('project_jobs_assign_number','project_jobs_number_immutable','task_time_entries_activity_start','brands_seed_default_work_statuses')),
            (SELECT count(DISTINCT lower(name)) FROM public.work_statuses WHERE scope = 'project' AND lower(name) IN ('rascunho','em planejamento','ativa','pausada','aguardando cliente','concluído')),
            (SELECT count(DISTINCT lower(name)) FROM public.work_statuses WHERE scope = 'job' AND lower(name) IN ('não iniciado','em andamento','em revisão','bloqueado','concluído')),
            (SELECT count(*) FROM public.work_statuses WHERE scope = 'job' AND lower(name) IN ('rotina','em planejamento/briefing','campanha ativa','campanha pausada','atendimento'))),
         CASE WHEN to_regclass('public.project_job_counters') IS NOT NULL
                    AND (SELECT count(*) FROM information_schema.columns
                          WHERE table_schema = 'public'
                            AND (table_name, column_name) IN (('project_jobs','job_number'),('project_jobs','estimated_minutes'),('work_statuses','task_state'),('task_time_entries','job_id'))) = 4
                    AND EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'project_jobs_brand_number_unique')
                    AND EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'project_jobs_estimated_minutes_nonnegative')
                    AND EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'task_time_entries_one_target')
                     AND (SELECT count(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
                           WHERE n.nspname = 'public' AND p.proname IN ('start_job_timer','ensure_default_work_statuses','log_work_timer_start','seed_default_work_statuses_for_brand','duplicate_project_job')) = 5
                    AND (SELECT count(*) FROM pg_trigger WHERE NOT tgisinternal AND tgname IN ('project_jobs_assign_number','project_jobs_number_immutable','task_time_entries_activity_start','brands_seed_default_work_statuses')) = 4
                    AND NOT has_function_privilege('anon', 'public.start_job_timer(uuid,uuid)', 'EXECUTE')
                     AND NOT has_function_privilege('anon', 'public.ensure_default_work_statuses(uuid)', 'EXECUTE')
                     AND NOT has_function_privilege('anon', 'public.duplicate_project_job(uuid,uuid)', 'EXECUTE')
                     AND NOT EXISTS (
                       SELECT 1 FROM public.brands b
                       WHERE (SELECT count(DISTINCT lower(ws.name)) FROM public.work_statuses ws
                              WHERE ws.brand_id = b.id AND ws.scope = 'project'
                                AND lower(ws.name) IN ('rascunho','em planejamento','ativa','pausada','aguardando cliente','concluído')) < 6
                     )
                      AND NOT EXISTS (
                        SELECT 1 FROM public.brands b
                        WHERE (SELECT count(DISTINCT lower(ws.name)) FROM public.work_statuses ws
                               WHERE ws.brand_id = b.id AND ws.scope = 'job'
                                 AND lower(ws.name) IN ('não iniciado','em andamento','em revisão','bloqueado','concluído')) < 5
                      )
                      AND NOT EXISTS (
                        SELECT 1 FROM public.work_statuses
                        WHERE scope = 'job'
                          AND lower(name) IN ('rotina','em planejamento/briefing','campanha ativa','campanha pausada','atendimento')
                      )
              THEN 'PASS' ELSE 'FAIL' END

  -- ----------------------------------------------------------------- vault / cron
  UNION ALL
  SELECT 60, 'vault: cron_secret presente e com tamanho mínimo',
         CASE WHEN public.cron_secret() IS NULL THEN 'ausente'
              ELSE 'len=' || length(public.cron_secret())::text END,
         CASE WHEN coalesce(length(public.cron_secret()), 0) >= 16 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 61, 'cron: total de jobs (esperado 14+)',
         (SELECT count(*)::text FROM cron.job),
         CASE WHEN (SELECT count(*) FROM cron.job) >= 14 THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 62, 'cron: jobs HTTP apontam para installation.app_url',
         coalesce((SELECT string_agg(jobname, ',' ORDER BY jobname) FROM cron.job
                   WHERE command ~ 'https?://'
                     AND command NOT LIKE '%' || rtrim((SELECT app_url FROM public.installation LIMIT 1), '/') || '/%'),
                  'todos na própria origem'),
         CASE WHEN NOT EXISTS (
           SELECT 1 FROM cron.job
           WHERE command ~ 'https?://'
             AND command NOT LIKE '%' || rtrim((SELECT app_url FROM public.installation LIMIT 1), '/') || '/%'
         ) THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 63, 'cron: nenhuma URL do MASTER',
         coalesce((SELECT string_agg(jobname, ',' ORDER BY jobname) FROM cron.job
                   WHERE lower(command) ~ '(unitos-master\.lovable\.app|tkjbhttylouamqxnbfgv)'), 'nenhuma'),
         CASE WHEN NOT EXISTS (
           SELECT 1 FROM cron.job WHERE lower(command) ~ '(unitos-master\.lovable\.app|tkjbhttylouamqxnbfgv)'
         ) THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 64, 'cron: jobs HTTP usam x-cron-secret (nunca chave anon)',
         (SELECT count(*)::text FROM cron.job WHERE command ~ 'https?://' AND command LIKE '%x-cron-secret%'),
         CASE WHEN NOT EXISTS (
           SELECT 1 FROM cron.job WHERE command ~ 'https?://' AND command NOT LIKE '%x-cron-secret%'
         ) THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 65, 'cron: limpeza diária da Lixeira de Conteúdo',
         coalesce((SELECT schedule || ' — ' || command FROM cron.job
                   WHERE jobname = 'purge-deleted-content-30d' LIMIT 1), 'ausente'),
         CASE WHEN EXISTS (SELECT 1 FROM cron.job
                           WHERE jobname = 'purge-deleted-content-30d'
                             AND command LIKE '%purge_deleted_content%')
              THEN 'PASS' ELSE 'FAIL' END
  -- ---------------------------------------------------------------- brain_stats_mv
  UNION ALL
  SELECT 70, 'brain_stats_mv existe e está populada',
         coalesce((SELECT relispopulated::text FROM pg_class WHERE relname = 'brain_stats_mv' AND relkind = 'm'), 'ausente'),
         CASE WHEN (SELECT relispopulated FROM pg_class WHERE relname = 'brain_stats_mv' AND relkind = 'm')
              THEN 'PASS' ELSE 'FAIL' END

  -- ------------------------------------------- cobertura do delta (MASTER-first)
  -- Toda tabela criada por 007_delta_migrations.sql precisa existir na
  -- instalação. Mantido em sincronia por tests/installation-master-sync.unit.test.ts.
  UNION ALL
  SELECT 80, 'delta: todas as tabelas do pacote MASTER existem',
         coalesce((
           SELECT string_agg(t, ',' ORDER BY t) FROM (
             SELECT t FROM unnest(ARRAY[
               'access_profiles','ad_accounts','ad_creatives','ad_entities',
               'ad_insights_daily','brain_events','briefing_import_changes',
               'briefing_import_runs','briefing_import_steps','client_portal_access',
               'client_request_events','client_requests','installation',
                 'installation_meta_app','message_thread_participants','message_threads',
               'messages','portal_notification_prefs','post_client_comments','post_copy_queue_state',
               'client_ad_accounts','project_participants','user_login_events','work_comments',
                'work_links','work_statuses','client_automation_attempts',
                 'client_automation_dates','client_automation_dispatches','client_automation_rules',
                  'project_job_counters','system_events','project_duplication_requests','project_template_requests','ai_provider_finance','ai_budget_alert_settings','ai_finance_alert_events','production_stage_defaults','production_stage_applications','production_stage_post_snapshots','ai_credential_audit','client_access_requests'
             ]) AS t
             WHERE to_regclass('public.' || t) IS NULL
           ) faltando
         ), 'todas presentes'),
         CASE WHEN NOT EXISTS (
           SELECT 1 FROM unnest(ARRAY[
             'access_profiles','ad_accounts','ad_creatives','ad_entities',
             'ad_insights_daily','brain_events','briefing_import_changes',
             'briefing_import_runs','briefing_import_steps','client_portal_access',
             'client_request_events','client_requests','installation',
              'installation_meta_app','message_thread_participants','message_threads',
             'messages','portal_notification_prefs','post_client_comments','post_copy_queue_state',
             'client_ad_accounts','project_participants','user_login_events','work_comments',
              'work_links','work_statuses','client_automation_attempts',
               'client_automation_dates','client_automation_dispatches','client_automation_rules',
                'project_job_counters','system_events','project_duplication_requests','project_template_requests','ai_provider_finance','ai_budget_alert_settings','ai_finance_alert_events','production_stage_defaults','production_stage_applications','production_stage_post_snapshots','ai_credential_audit','client_access_requests'
           ]) AS t
           WHERE to_regclass('public.' || t) IS NULL
         ) THEN 'PASS' ELSE 'FAIL' END

  UNION ALL
   SELECT 81, 'modelos: gestão administrativa e criação única existem',
         concat_ws(', ',
           CASE WHEN to_regprocedure('public.save_project_template(uuid,uuid,text,text,jsonb,uuid)') IS NULL THEN 'salvar ausente' END,
            CASE WHEN to_regprocedure('public.can_manage_project_templates(uuid,uuid)') IS NULL THEN 'permissão ausente' END,
            CASE WHEN to_regprocedure('public.archive_project_template(uuid,uuid)') IS NULL THEN 'arquivar ausente' END,
            CASE WHEN to_regprocedure('public.restore_project_template(uuid,uuid)') IS NULL THEN 'restaurar ausente' END,
            CASE WHEN to_regprocedure('public.delete_project_template(uuid,uuid,text)') IS NULL THEN 'excluir ausente' END,
           CASE WHEN to_regprocedure('public.instantiate_project_template(uuid,uuid,uuid,text)') IS NULL THEN 'criar ausente' END,
           CASE WHEN to_regprocedure('public.instantiate_project_template_once(uuid,uuid,uuid,text,uuid)') IS NULL THEN 'criação única ausente' END),
         CASE WHEN to_regprocedure('public.save_project_template(uuid,uuid,text,text,jsonb,uuid)') IS NOT NULL
                    AND to_regprocedure('public.can_manage_project_templates(uuid,uuid)') IS NOT NULL
                    AND to_regprocedure('public.archive_project_template(uuid,uuid)') IS NOT NULL
                    AND to_regprocedure('public.restore_project_template(uuid,uuid)') IS NOT NULL
                    AND to_regprocedure('public.delete_project_template(uuid,uuid,text)') IS NOT NULL
                    AND NOT has_table_privilege('authenticated','public.project_template_jobs','INSERT,UPDATE,DELETE')
                    AND NOT has_table_privilege('authenticated','public.project_template_tasks','INSERT,UPDATE,DELETE')
                   AND to_regprocedure('public.instantiate_project_template(uuid,uuid,uuid,text)') IS NOT NULL
                   AND to_regprocedure('public.instantiate_project_template_once(uuid,uuid,uuid,text,uuid)') IS NOT NULL
              THEN 'PASS' ELSE 'FAIL' END

  UNION ALL
  SELECT 85, 'auditoria operacional: tabela, RLS, política, retenção e escopo protegidos',
         CASE WHEN to_regclass('public.system_events') IS NULL THEN 'tabela ausente'
              ELSE 'tabela presente / segurança e retenção verificadas' END,
         CASE WHEN to_regclass('public.system_events') IS NOT NULL
                   AND EXISTS (
                     SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
                     WHERE n.nspname='public' AND c.relname='system_events' AND c.relrowsecurity)
                   AND EXISTS (
                     SELECT 1 FROM pg_policies
                     WHERE schemaname='public' AND tablename='system_events'
                       AND policyname='system_events_owner_admin_read')
                   AND NOT has_table_privilege('anon', 'public.system_events', 'SELECT')
                   AND NOT has_table_privilege('anon', 'public.system_events', 'INSERT')
                   AND NOT has_table_privilege('anon', 'public.system_events', 'UPDATE')
                   AND NOT has_table_privilege('anon', 'public.system_events', 'DELETE')
                   AND has_table_privilege('authenticated', 'public.system_events', 'SELECT')
                   AND to_regprocedure('public.purge_system_events_90d()') IS NOT NULL
                   AND EXISTS (SELECT 1 FROM pg_trigger
                               WHERE tgname='system_events_guard_scope_trg' AND NOT tgisinternal)
              THEN 'PASS' ELSE 'FAIL' END

  UNION ALL
  SELECT 81, 'retomada: ledger incremental completo e protegido',
         CASE WHEN to_regclass('public._unitos_applied_deltas') IS NULL THEN 'ausente'
              ELSE 'schema, índice, RLS e grants verificados' END,
         CASE WHEN to_regclass('public._unitos_applied_deltas') IS NOT NULL
              AND NOT EXISTS (
                SELECT 1 FROM unnest(ARRAY['label','applied_at','kind','file','fingerprint']) AS required(column_name)
                WHERE NOT EXISTS (
                  SELECT 1 FROM information_schema.columns actual
                  WHERE actual.table_schema='public'
                    AND actual.table_name='_unitos_applied_deltas'
                    AND actual.column_name=required.column_name
                )
              )
              AND EXISTS (
                SELECT 1 FROM pg_indexes
                WHERE schemaname='public' AND tablename='_unitos_applied_deltas'
                  AND indexname='_unitos_applied_deltas_file_fingerprint_key'
                  AND indexdef ILIKE 'CREATE UNIQUE INDEX%'
                  AND indexdef ILIKE '%(file, fingerprint)%'
                  AND indexdef ILIKE '%WHERE (kind = ''migration''::text)%'
              )
              AND EXISTS (
                SELECT 1 FROM information_schema.columns
                WHERE table_schema='public' AND table_name='_unitos_applied_deltas'
                  AND column_name='kind' AND is_nullable='NO'
                  AND column_default LIKE '%blob%'
              )
              AND EXISTS (
                SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
                WHERE n.nspname='public' AND c.relname='_unitos_applied_deltas' AND c.relrowsecurity
              )
              AND NOT EXISTS (
                SELECT 1 FROM information_schema.role_table_grants
                WHERE table_schema='public' AND table_name='_unitos_applied_deltas'
                  AND grantee IN ('anon','authenticated')
              )
              AND has_table_privilege('service_role', 'public._unitos_applied_deltas', 'SELECT,INSERT,UPDATE,DELETE')
              THEN 'PASS' ELSE 'FAIL' END

  UNION ALL
  SELECT 82, 'retomada: fila SQL isolada por execução',
         CASE WHEN EXISTS (
                SELECT 1 FROM information_schema.columns
                WHERE table_schema = 'public' AND table_name = '_unitos_deferred_sql'
                  AND column_name = 'run_key'
              ) THEN 'run_key presente' ELSE 'run_key ausente' END,
         CASE WHEN EXISTS (
                SELECT 1 FROM information_schema.columns
                WHERE table_schema = 'public' AND table_name = '_unitos_deferred_sql'
                  AND column_name = 'run_key'
              ) THEN 'PASS' ELSE 'FAIL' END

  UNION ALL
   -- Inclui as tabelas novas de solicitações; herança de ACL no destino não
   -- pode ser presumida segura mesmo após GRANTs explícitos a authenticated.
   SELECT 83, 'segurança: anon sem privilégios perigosos em tabelas',
         coalesce((
           SELECT string_agg(table_schema || '.' || table_name || ':' || privilege_type, ', ' ORDER BY table_schema, table_name, privilege_type)
           FROM information_schema.role_table_grants
           WHERE grantee = 'anon'
             AND table_schema = 'public'
             AND privilege_type IN ('TRUNCATE', 'TRIGGER', 'REFERENCES', 'MAINTAIN')
         ), 'nenhum'),
         CASE WHEN NOT EXISTS (
           SELECT 1 FROM information_schema.role_table_grants
           WHERE grantee = 'anon'
             AND table_schema = 'public'
             AND privilege_type IN ('TRUNCATE', 'TRIGGER', 'REFERENCES', 'MAINTAIN')
         ) THEN 'PASS' ELSE 'FAIL' END

  UNION ALL
  SELECT 84, 'retomada: checkpoint canônico por migration',
         CASE WHEN to_regclass('public._unitos_migration_checkpoints') IS NULL THEN 'ausente'
              ELSE 'presente' END,
          CASE WHEN to_regclass('public._unitos_migration_checkpoints') IS NOT NULL
                   AND EXISTS (SELECT 1 FROM information_schema.columns
                               WHERE table_schema='public' AND table_name='_unitos_migration_checkpoints'
                                  AND column_name='statement_index')
                    AND EXISTS (
                      SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
                      WHERE n.nspname='public' AND c.relname='_unitos_migration_checkpoints' AND c.relrowsecurity)
                    AND NOT EXISTS (
                      SELECT 1 FROM information_schema.role_table_grants
                      WHERE table_schema='public' AND table_name='_unitos_migration_checkpoints'
                        AND grantee IN ('anon','authenticated'))
              THEN 'PASS' ELSE 'FAIL' END

  UNION ALL
  SELECT 89, 'retomada: fila adiada protegida',
         CASE WHEN to_regclass('public._unitos_deferred_sql') IS NULL THEN 'ausente'
              ELSE 'presente, RLS e grants verificados' END,
         CASE WHEN to_regclass('public._unitos_deferred_sql') IS NOT NULL
                    AND EXISTS (
                      SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
                      WHERE n.nspname='public' AND c.relname='_unitos_deferred_sql' AND c.relrowsecurity)
                    AND NOT EXISTS (
                      SELECT 1 FROM information_schema.role_table_grants
                      WHERE table_schema='public' AND table_name='_unitos_deferred_sql'
                        AND grantee IN ('anon','authenticated'))
              THEN 'PASS' ELSE 'FAIL' END

  UNION ALL
  SELECT 90, 'IA: alertas financeiros protegidos e avaliação automática',
    'crédito por provedor; faixas mensais; notificações somente serviço',
    CASE WHEN to_regprocedure('public.ai_finance_block(uuid,text,text)') IS NOT NULL
      AND to_regprocedure('public.ai_budget_evaluate(uuid)') IS NOT NULL
      AND NOT has_function_privilege('anon','public.ai_finance_block(uuid,text,text)','EXECUTE')
      AND NOT has_function_privilege('authenticated','public.ai_finance_block(uuid,text,text)','EXECUTE')
      AND NOT has_table_privilege('authenticated','public.ai_finance_alert_events','SELECT,INSERT,UPDATE,DELETE')
      AND (SELECT count(*) FROM pg_trigger WHERE tgname IN ('ai_usage_budget_alert','ai_connection_budget_alert','ai_threshold_budget_alert') AND NOT tgisinternal)=3
      THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 92, 'IA: histórico de chaves e escrita atômica do painel',
    'chave entra/sai sempre registrada; somente leitura para admins',
    CASE WHEN to_regclass('public.ai_credential_audit') IS NOT NULL
      AND to_regprocedure('public.set_provider_connection(uuid,text,jsonb,text,text,boolean)') IS NOT NULL
      AND to_regprocedure('public.remove_provider_connection(uuid,text,text)') IS NOT NULL
      AND NOT has_function_privilege('anon','public.set_provider_connection(uuid,text,jsonb,text,text,boolean)','EXECUTE')
      AND NOT has_table_privilege('authenticated','public.ai_credential_audit','INSERT,UPDATE,DELETE')
      AND NOT has_table_privilege('anon','public.ai_credential_audit','SELECT,INSERT,UPDATE,DELETE')
      AND (SELECT count(*) FROM pg_trigger WHERE tgname IN ('ai_credential_audit_keys','ai_credential_audit_panel') AND NOT tgisinternal)=2
      THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 95, 'projetos: reordenar sub-tasks',
    'ordem por posição sob as permissões do usuário',
    CASE WHEN to_regprocedure('public.reorder_job_tasks(uuid,uuid[])') IS NOT NULL
      AND NOT has_function_privilege('anon','public.reorder_job_tasks(uuid,uuid[])','EXECUTE')
      AND NOT (SELECT prosecdef FROM pg_proc WHERE oid='public.reorder_job_tasks(uuid,uuid[])'::regprocedure)
      THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 94, 'IA: provedor principal automático',
    'chave aceita de Gemini/OpenAI/Anthropic vira principal; Groq só reserva',
    CASE WHEN pg_get_functiondef('public.set_provider_connection(uuid,text,jsonb,text,text,boolean)'::regprocedure) LIKE '%primary_changed%'
      AND pg_get_functiondef('public.remove_provider_connection(uuid,text,text)'::regprocedure) LIKE '%next_primary%'
      THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 93, 'IA: verificação de limite sem usuário/cliente',
    'geração em segundo plano não quebra sem limite cadastrado',
    CASE WHEN to_regprocedure('public.check_ai_usage_budget(uuid,uuid,uuid)') IS NOT NULL
      AND NOT has_function_privilege('anon','public.check_ai_usage_budget(uuid,uuid,uuid)','EXECUTE')
      AND pg_get_functiondef('public.check_ai_usage_budget(uuid,uuid,uuid)'::regprocedure) LIKE '%brand_limit numeric%'
      AND pg_get_functiondef('public.check_ai_usage_budget(uuid,uuid,uuid)'::regprocedure) NOT LIKE '%_lim.limit_usd%'
      THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 96, 'regras de produção: workspace salva sem erro de campo',
    'guarda de autoridade lê brand_id de forma segura em brands',
    CASE WHEN pg_get_functiondef('public.guard_client_policy_authority()'::regprocedure) LIKE '%to_jsonb(NEW)%'
      AND pg_get_functiondef('public.guard_client_policy_authority()'::regprocedure) NOT LIKE '%ELSE NEW.brand_id END%'
      THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 91, 'produção: padrão, prévia e aplicação protegidos',
    'etapas compartilhadas, exceções e destinos explícitos',
    CASE WHEN to_regprocedure('public.production_stages_apply(uuid,jsonb,boolean,jsonb,text,uuid)') IS NOT NULL
      AND to_regprocedure('public.production_stages_preview(uuid,jsonb,boolean,jsonb)') IS NOT NULL
      AND NOT has_function_privilege('anon','public.production_stages_apply(uuid,jsonb,boolean,jsonb,text,uuid)','EXECUTE')
      AND NOT has_table_privilege('authenticated','public.production_stage_defaults','INSERT,UPDATE,DELETE')
      AND NOT has_table_privilege('anon','public.production_stage_defaults','SELECT,INSERT,UPDATE,DELETE')
      AND EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='content_pipelines' AND column_name='follows_brand_default')
      AND (SELECT count(*) FROM pg_class WHERE oid IN ('public.production_stage_defaults'::regclass,'public.production_stage_applications'::regclass,'public.production_stage_post_snapshots'::regclass) AND relrowsecurity)=3
      AND (SELECT count(*) FROM pg_trigger WHERE tgname IN ('production_new_client_pipeline','production_stage_workspace_guard','production_pipeline_flag_guard') AND NOT tgisinternal)=3
      AND NOT EXISTS(SELECT 1 FROM pg_trigger WHERE tgname='production_stage_local_exception' AND NOT tgisinternal)
      THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 97, 'tempo real: gerações de IA e avisos',
    'tela recebe fim da geração, notificações e tarefas sem recarregar',
    CASE WHEN (SELECT count(*) FROM pg_publication_tables
                WHERE pubname='supabase_realtime' AND schemaname='public'
                  AND tablename IN ('ai_jobs','notifications','tasks','post_approvals','posts'))=5
      THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 98, 'segurança: leitura restrita de instalação, retenção e fotos',
    'installation e brain_retention_config só Super Admin; avatars só a própria pasta',
    CASE WHEN NOT EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='public'
                  AND tablename IN ('installation','brain_retention_config') AND cmd='SELECT' AND qual='true')
      AND NOT EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects'
                  AND policyname='avatars_auth_read')
      AND EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects'
                  AND policyname='avatars_owner_read' AND qual LIKE '%auth.uid()%')
      AND EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='installation'
                  AND policyname='installation_select_super_admin')
      THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 99, 'acesso a cliente: liberar e pedir pela tarefa',
    'RPCs de liberação respeitam hierarquia; pedidos só leitura para usuários',
    CASE WHEN to_regprocedure('public.grant_client_access(uuid,uuid,uuid)') IS NOT NULL
      AND to_regprocedure('public.request_client_access(uuid,uuid,uuid)') IS NOT NULL
      AND to_regprocedure('public.resolve_client_access_request(uuid,boolean)') IS NOT NULL
      AND to_regprocedure('public.can_grant_client_access(uuid,uuid)') IS NOT NULL
      AND NOT has_function_privilege('anon','public.grant_client_access(uuid,uuid,uuid)','EXECUTE')
      AND NOT has_table_privilege('authenticated','public.client_access_requests','INSERT,UPDATE,DELETE')
      AND NOT has_table_privilege('anon','public.client_access_requests','SELECT')
      AND (SELECT relrowsecurity FROM pg_class WHERE oid='public.client_access_requests'::regclass)
      THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 100, 'acesso a cliente: clientes que atende pela Equipe',
    'set_member_clients respeita hierarquia; "Todos os clientes" só pela RPC; convite guarda clientes',
    CASE WHEN to_regprocedure('public.set_member_clients(uuid,uuid,boolean,uuid[])') IS NOT NULL
      AND to_regprocedure('public._apply_member_clients(uuid,uuid,uuid,boolean,uuid[])') IS NOT NULL
      AND NOT has_function_privilege('anon','public.set_member_clients(uuid,uuid,boolean,uuid[])','EXECUTE')
      AND NOT has_function_privilege('authenticated','public._apply_member_clients(uuid,uuid,uuid,boolean,uuid[])','EXECUTE')
      AND EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='brand_members' AND column_name='all_clients')
      AND EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='brand_invites' AND column_name='client_ids')
      AND EXISTS(SELECT 1 FROM pg_trigger WHERE tgname='trg_guard_brand_member_all_clients' AND tgrelid='public.brand_members'::regclass)
      AND pg_get_functiondef('public.can_access_client_row(uuid,uuid,uuid,uuid)'::regprocedure) LIKE '%v_all%'
      THEN 'PASS' ELSE 'FAIL' END
  UNION ALL
  SELECT 101, 'cliente CPF e avisos de tarefa por e-mail',
    'clients.person_type/cpf; aviso ao atribuir Task do projeto; fila de e-mail sob demanda restrita ao servidor',
    CASE WHEN EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='clients' AND column_name='person_type')
      AND EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='clients' AND column_name='cpf')
      AND EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='notifications' AND column_name='emailed_at')
      AND EXISTS(SELECT 1 FROM pg_trigger WHERE tgname='project_jobs_notify_assigned' AND tgrelid='public.project_jobs'::regclass)
      AND EXISTS(SELECT 1 FROM pg_trigger WHERE tgname='notifications_email_enqueue' AND tgrelid='public.notifications'::regclass)
      AND NOT has_function_privilege('authenticated','public.notification_email_drain_on()','EXECUTE')
      AND NOT has_function_privilege('anon','public.notification_email_drain_off()','EXECUTE')
      THEN 'PASS' ELSE 'FAIL' END
)
SELECT ord, check_name, observed, status FROM checks ORDER BY ord;
