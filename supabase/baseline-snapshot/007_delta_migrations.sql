-- =============================================================================
-- 007_delta_migrations.sql — DELTA do baseline.
--
-- O dump `001_initial_schema.sql` foi tirado em 2026-08-29 (migration
-- 20260829130645). Tudo que entrou depois vive aqui, na ordem cronologica
-- original das migrations, para que uma instalacao nova nasca identica ao
-- MASTER (briefing import por IA, workspace singleton, Installation Manager,
-- leases de ai_jobs, autoridade de integracao, /setup, etc).
--
-- Gerado por: supabase/baseline-snapshot/tools/build_delta.py
-- Aplicar DEPOIS de 005_auth_trigger.sql e ANTES de 003_storage_buckets.sql.
-- Nao editar a mao: regenerar quando novas migrations forem criadas.
-- =============================================================================


-- ---------------------------------------------------------------------------
-- 20260829192349_ff418028-7401-404c-92d9-be9b0e29e2bd.sql
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.briefing_import_runs (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  ai_job_id uuid REFERENCES public.ai_jobs(id) ON DELETE SET NULL,
  created_by uuid,
  source_kind text NOT NULL DEFAULT 'document',
  document_id uuid REFERENCES public.client_documents(id) ON DELETE SET NULL,
  raw_text text,
  status text NOT NULL DEFAULT 'queued',
  current_step text,
  attempt integer NOT NULL DEFAULT 0,
  idempotency_key text,
  input_fingerprint text,
  model text,
  provider text,
  base_version_id uuid REFERENCES public.brand_briefing_versions(id) ON DELETE SET NULL,
  applied_version_id uuid REFERENCES public.brand_briefing_versions(id) ON DELETE SET NULL,
  summary text,
  counts jsonb NOT NULL DEFAULT '{}'::jsonb,
  confidence numeric,
  speakers jsonb NOT NULL DEFAULT '[]'::jsonb,
  error text,
  error_kind text,
  tokens_in integer,
  tokens_out integer,
  cost_cents numeric,
  started_at timestamptz,
  finished_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT briefing_import_runs_source_kind_chk
    CHECK (source_kind IN ('document','paste','transcript','url')),
  CONSTRAINT briefing_import_runs_status_chk
    CHECK (status IN ('queued','running','proposed','applying','applied','failed','cancelled','discarded'))
);

CREATE INDEX IF NOT EXISTS briefing_import_runs_scope_idx
  ON public.briefing_import_runs (brand_id, client_id, created_at DESC);
CREATE INDEX IF NOT EXISTS briefing_import_runs_document_idx
  ON public.briefing_import_runs (document_id) WHERE document_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS briefing_import_runs_job_idx
  ON public.briefing_import_runs (ai_job_id) WHERE ai_job_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS briefing_import_runs_active_key_idx
  ON public.briefing_import_runs (brand_id, client_id, source_kind, input_fingerprint)
  WHERE input_fingerprint IS NOT NULL
    AND status IN ('queued','running','proposed','applying');

GRANT SELECT, INSERT, UPDATE, DELETE ON public.briefing_import_runs TO authenticated;
GRANT ALL ON public.briefing_import_runs TO service_role;
ALTER TABLE public.briefing_import_runs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "briefing imports in client scope read" ON public.briefing_import_runs;
CREATE POLICY "briefing imports in client scope read" ON public.briefing_import_runs
  FOR SELECT TO authenticated USING (public.client_in_scope(client_id, brand_id));
DROP POLICY IF EXISTS "briefing imports in client scope insert" ON public.briefing_import_runs;
CREATE POLICY "briefing imports in client scope insert" ON public.briefing_import_runs
  FOR INSERT TO authenticated WITH CHECK (public.client_in_scope(client_id, brand_id));
DROP POLICY IF EXISTS "briefing imports in client scope update" ON public.briefing_import_runs;
CREATE POLICY "briefing imports in client scope update" ON public.briefing_import_runs
  FOR UPDATE TO authenticated USING (public.client_in_scope(client_id, brand_id))
  WITH CHECK (public.client_in_scope(client_id, brand_id));
DROP POLICY IF EXISTS "briefing imports in client scope delete" ON public.briefing_import_runs;
CREATE POLICY "briefing imports in client scope delete" ON public.briefing_import_runs
  FOR DELETE TO authenticated USING (public.client_in_scope(client_id, brand_id));

CREATE TABLE IF NOT EXISTS public.briefing_import_steps (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  run_id uuid NOT NULL REFERENCES public.briefing_import_runs(id) ON DELETE CASCADE,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  step text NOT NULL,
  status text NOT NULL DEFAULT 'pending',
  attempt integer NOT NULL DEFAULT 0,
  input_ref text,
  output jsonb,
  error text,
  error_kind text,
  duration_ms integer,
  started_at timestamptz,
  finished_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT briefing_import_steps_step_chk
    CHECK (step IN ('ingest','extract','interpret','diff','propose','apply')),
  CONSTRAINT briefing_import_steps_status_chk
    CHECK (status IN ('pending','running','done','failed','skipped')),
  CONSTRAINT briefing_import_steps_unique UNIQUE (run_id, step)
);

CREATE INDEX IF NOT EXISTS briefing_import_steps_run_idx ON public.briefing_import_steps (run_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.briefing_import_steps TO authenticated;
GRANT ALL ON public.briefing_import_steps TO service_role;
ALTER TABLE public.briefing_import_steps ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "briefing import steps in client scope read" ON public.briefing_import_steps;
CREATE POLICY "briefing import steps in client scope read" ON public.briefing_import_steps
  FOR SELECT TO authenticated USING (public.client_in_scope(client_id, brand_id));
DROP POLICY IF EXISTS "briefing import steps in client scope insert" ON public.briefing_import_steps;
CREATE POLICY "briefing import steps in client scope insert" ON public.briefing_import_steps
  FOR INSERT TO authenticated WITH CHECK (public.client_in_scope(client_id, brand_id));
DROP POLICY IF EXISTS "briefing import steps in client scope update" ON public.briefing_import_steps;
CREATE POLICY "briefing import steps in client scope update" ON public.briefing_import_steps
  FOR UPDATE TO authenticated USING (public.client_in_scope(client_id, brand_id))
  WITH CHECK (public.client_in_scope(client_id, brand_id));
DROP POLICY IF EXISTS "briefing import steps in client scope delete" ON public.briefing_import_steps;
CREATE POLICY "briefing import steps in client scope delete" ON public.briefing_import_steps
  FOR DELETE TO authenticated USING (public.client_in_scope(client_id, brand_id));

CREATE TABLE IF NOT EXISTS public.briefing_import_changes (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  run_id uuid NOT NULL REFERENCES public.briefing_import_runs(id) ON DELETE CASCADE,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  field text NOT NULL,
  action text NOT NULL,
  current_value jsonb,
  proposed_value jsonb,
  confidence numeric,
  evidence jsonb NOT NULL DEFAULT '{}'::jsonb,
  decision text NOT NULL DEFAULT 'pending',
  decided_by uuid,
  decided_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT briefing_import_changes_action_chk
    CHECK (action IN ('create','update','keep','discard')),
  CONSTRAINT briefing_import_changes_decision_chk
    CHECK (decision IN ('pending','accepted','rejected')),
  CONSTRAINT briefing_import_changes_unique UNIQUE (run_id, field)
);

CREATE INDEX IF NOT EXISTS briefing_import_changes_run_idx ON public.briefing_import_changes (run_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.briefing_import_changes TO authenticated;
GRANT ALL ON public.briefing_import_changes TO service_role;
ALTER TABLE public.briefing_import_changes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "briefing import changes in client scope read" ON public.briefing_import_changes;
CREATE POLICY "briefing import changes in client scope read" ON public.briefing_import_changes
  FOR SELECT TO authenticated USING (public.client_in_scope(client_id, brand_id));
DROP POLICY IF EXISTS "briefing import changes in client scope insert" ON public.briefing_import_changes;
CREATE POLICY "briefing import changes in client scope insert" ON public.briefing_import_changes
  FOR INSERT TO authenticated WITH CHECK (public.client_in_scope(client_id, brand_id));
DROP POLICY IF EXISTS "briefing import changes in client scope update" ON public.briefing_import_changes;
CREATE POLICY "briefing import changes in client scope update" ON public.briefing_import_changes
  FOR UPDATE TO authenticated USING (public.client_in_scope(client_id, brand_id))
  WITH CHECK (public.client_in_scope(client_id, brand_id));
DROP POLICY IF EXISTS "briefing import changes in client scope delete" ON public.briefing_import_changes;
CREATE POLICY "briefing import changes in client scope delete" ON public.briefing_import_changes
  FOR DELETE TO authenticated USING (public.client_in_scope(client_id, brand_id));

DROP TRIGGER IF EXISTS briefing_import_runs_touch ON public.briefing_import_runs;
CREATE TRIGGER briefing_import_runs_touch BEFORE UPDATE ON public.briefing_import_runs
  FOR EACH ROW EXECUTE FUNCTION public.brain_touch_updated_at();
DROP TRIGGER IF EXISTS briefing_import_steps_touch ON public.briefing_import_steps;
CREATE TRIGGER briefing_import_steps_touch BEFORE UPDATE ON public.briefing_import_steps
  FOR EACH ROW EXECUTE FUNCTION public.brain_touch_updated_at();
DROP TRIGGER IF EXISTS briefing_import_changes_touch ON public.briefing_import_changes;
CREATE TRIGGER briefing_import_changes_touch BEFORE UPDATE ON public.briefing_import_changes
  FOR EACH ROW EXECUTE FUNCTION public.brain_touch_updated_at();

-- ---------------------------------------------------------------------------
-- 20260830012943_1e8a6c61-a3d6-43be-9d97-12ddc1f27551.sql
-- ---------------------------------------------------------------------------
DROP POLICY IF EXISTS "clients delete in scope" ON public.clients;
CREATE POLICY "clients delete admins only"
ON public.clients FOR DELETE TO authenticated
USING (
  public.can_access_client_row(id, brand_id, owner_user_id, auth.uid())
  AND public.app_access_role(auth.uid(), brand_id) = ANY (ARRAY['super_admin','admin'])
);

-- ---------------------------------------------------------------------------
-- 20260830013629_7e55f7aa-97a4-41e0-bbd5-bd7bf7bc0e2e.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.can_create_brand(_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT _user_id IS NOT NULL
    AND (
      -- super admin não tem limite
      public.is_super_admin(_user_id)
      OR (
        -- regra de 1 workspace por conta: bloqueia quem já é owner
        NOT EXISTS (
          SELECT 1 FROM public.brand_members bm
          WHERE bm.user_id = _user_id
            AND bm.is_active
            AND bm.role = 'owner'
        )
        AND (
          EXISTS (
            SELECT 1 FROM public.brand_members bm
            WHERE bm.user_id = _user_id
              AND bm.is_active
              AND bm.role IN ('owner', 'manager', 'user')
          )
          OR NOT EXISTS (
            SELECT 1 FROM public.client_members cm
            WHERE cm.user_id = _user_id
              AND cm.role = 'portal_client'
          )
        )
      )
    );
$$;

REVOKE ALL ON FUNCTION public.can_create_brand(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_create_brand(uuid) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 20260830144258_8994d9ad-22b9-42bc-b399-af3ad8ae7f0c.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.monthly_plans DROP CONSTRAINT IF EXISTS monthly_plans_status_check;

ALTER TABLE public.monthly_plans
  ADD CONSTRAINT monthly_plans_status_check
  CHECK (status = ANY (ARRAY[
    'draft'::text,
    'pending_client'::text,
    'client_approved'::text,
    'changes_requested'::text,
    'client_rejected'::text,
    'approved'::text,
    'archived'::text
  ]));

-- ---------------------------------------------------------------------------
-- 20260830160743_97d6eec2-f70f-4b06-8575-aa7d56293768.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.brands
  ADD COLUMN IF NOT EXISTS overage_policy text NOT NULL DEFAULT 'block';

ALTER TABLE public.clients
  ADD COLUMN IF NOT EXISTS overage_policy text;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'brands_overage_policy_check'
  ) THEN
    ALTER TABLE public.brands
      ADD CONSTRAINT brands_overage_policy_check
      CHECK (overage_policy IN ('block','warn'));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'clients_overage_policy_check'
  ) THEN
    ALTER TABLE public.clients
      ADD CONSTRAINT clients_overage_policy_check
      CHECK (overage_policy IS NULL OR overage_policy IN ('block','warn'));
  END IF;
END $$;

-- ---------------------------------------------------------------------------
-- 20260830213925_52084306-5ed3-4ae9-ab04-ac513317a4b2.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.meta_oauth_sessions ADD COLUMN IF NOT EXISTS state_nonce text;
CREATE UNIQUE INDEX IF NOT EXISTS meta_oauth_sessions_state_nonce_key ON public.meta_oauth_sessions (state_nonce) WHERE state_nonce IS NOT NULL;

-- ---------------------------------------------------------------------------
-- 20260830223040_03d0460b-87ec-497b-9a52-707fa822d041.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.meta_oauth_sessions
  ADD COLUMN IF NOT EXISTS revoked_at timestamptz,
  ADD COLUMN IF NOT EXISTS revoked_reason text;

CREATE INDEX IF NOT EXISTS meta_oauth_sessions_brand_active_idx
  ON public.meta_oauth_sessions (brand_id, created_at DESC)
  WHERE revoked_at IS NULL;

UPDATE public.meta_oauth_sessions s
SET revoked_at = now(),
    revoked_reason = 'Backfill: workspace sem canais Meta ativos'
WHERE s.revoked_at IS NULL
  AND NOT EXISTS (
    SELECT 1 FROM public.social_connections c
    WHERE c.brand_id = s.brand_id
      AND c.provider = 'meta'
      AND c.status <> 'revoked'
  );

-- ---------------------------------------------------------------------------
-- 20260830231417_2a6e8dc6-b91b-4882-bc5d-c6734500e7e0.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.social_connections
  ADD COLUMN IF NOT EXISTS meta_business_id text,
  ADD COLUMN IF NOT EXISTS meta_business_name text;

ALTER TABLE public.meta_oauth_sessions
  ADD COLUMN IF NOT EXISTS businesses jsonb NOT NULL DEFAULT '[]'::jsonb;

CREATE INDEX IF NOT EXISTS social_connections_brand_meta_business_idx
  ON public.social_connections (brand_id, provider, meta_business_id);

CREATE INDEX IF NOT EXISTS meta_oauth_sessions_brand_active_idx
  ON public.meta_oauth_sessions (brand_id, created_at DESC)
  WHERE revoked_at IS NULL;

-- ---------------------------------------------------------------------------
-- 20260831002750_03568d12-1609-4489-be77-a9bd7a744b51.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.monthly_plan_topics
  ADD COLUMN IF NOT EXISTS suggested_at timestamptz,
  ADD COLUMN IF NOT EXISTS suggested_slot_rationale text,
  ADD COLUMN IF NOT EXISTS suggested_confidence text;

ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS proposed_at timestamptz,
  ADD COLUMN IF NOT EXISTS schedule_status text NOT NULL DEFAULT 'none',
  ADD COLUMN IF NOT EXISTS schedule_approved_at timestamptz,
  ADD COLUMN IF NOT EXISTS schedule_approved_by uuid,
  ADD COLUMN IF NOT EXISTS schedule_client_decision_at timestamptz,
  ADD COLUMN IF NOT EXISTS schedule_client_comment text;

CREATE INDEX IF NOT EXISTS posts_proposed_at_idx
  ON public.posts (brand_id, client_id, proposed_at)
  WHERE proposed_at IS NOT NULL;

CREATE OR REPLACE FUNCTION public.posts_validate_schedule_status()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF NEW.schedule_status IS NULL THEN
    NEW.schedule_status := 'none';
  END IF;
  IF NEW.schedule_status NOT IN ('none','proposed','internal_approved','client_pending','client_changes','reserved') THEN
    RAISE EXCEPTION 'invalid schedule_status: %', NEW.schedule_status;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS posts_validate_schedule_status ON public.posts;
CREATE TRIGGER posts_validate_schedule_status
  BEFORE INSERT OR UPDATE ON public.posts
  FOR EACH ROW EXECUTE FUNCTION public.posts_validate_schedule_status();

-- ---------------------------------------------------------------------------
-- 20260831014531_67066e9f-80b8-44f8-ac23-2064e851b7e0.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.social_posts
  ADD COLUMN IF NOT EXISTS next_attempt_at timestamptz,
  ADD COLUMN IF NOT EXISTS rate_limit_retries integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS deferred_since timestamptz;

CREATE INDEX IF NOT EXISTS social_posts_next_attempt_idx
  ON public.social_posts (status, next_attempt_at)
  WHERE status = 'scheduled';

CREATE OR REPLACE FUNCTION public.claim_scheduled_social_posts(p_limit integer DEFAULT 20)
 RETURNS TABLE(id uuid, brand_id uuid, client_id uuid, connection_id uuid, provider text, placement text, caption text, hashtags text[], mentions text[], media jsonb, publish_attempts integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  RETURN QUERY
  WITH candidates AS (
    SELECT sp.id
    FROM public.social_posts sp
    JOIN public.social_connections sc ON sc.id = sp.connection_id
    WHERE sp.status = 'scheduled'
      AND sp.scheduled_at IS NOT NULL
      AND sp.scheduled_at <= now()
      -- Backoff: item adiado por limite temporário da Meta só volta ao tempo devido.
      AND (sp.next_attempt_at IS NULL OR sp.next_attempt_at <= now())
      AND (sp.publish_locked_at IS NULL OR sp.publish_locked_at < now() - interval '10 minutes')
      AND sp.publish_attempts < 5
      AND sc.brand_id = sp.brand_id
      AND (
        sp.client_id IS NULL
        OR EXISTS (
          SELECT 1
          FROM public.client_social_accounts csa
          WHERE csa.connection_id = sp.connection_id
            AND csa.client_id = sp.client_id
            AND csa.brand_id = sp.brand_id
        )
      )
    ORDER BY sp.scheduled_at ASC
    LIMIT p_limit
    FOR UPDATE OF sp SKIP LOCKED
  ),
  locked AS (
    UPDATE public.social_posts sp
       SET publish_locked_at = now(),
           status = 'publishing',
           updated_at = now()
      FROM candidates c
     WHERE sp.id = c.id
     RETURNING sp.id, sp.brand_id, sp.client_id, sp.connection_id, sp.provider,
               sp.placement, sp.caption, sp.hashtags, sp.mentions, sp.media,
               sp.publish_attempts
  )
  SELECT * FROM locked;
END;
$function$;

-- Adia a publicação sem consumir tentativa (limite temporário da Meta).
-- Depois de 8 adiamentos ou 6h de espera, vira falha visível com mensagem clara.
CREATE OR REPLACE FUNCTION public.mark_social_post_deferred(
  p_post_id uuid,
  p_error text,
  p_retry_at timestamptz
)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_since timestamptz;
  v_retries int;
BEGIN
  SELECT COALESCE(deferred_since, now()), rate_limit_retries
    INTO v_since, v_retries
    FROM public.social_posts
   WHERE id = p_post_id;

  IF v_retries IS NULL THEN
    RETURN;
  END IF;

  IF v_retries + 1 >= 8 OR v_since < now() - interval '6 hours' THEN
    UPDATE public.social_posts
       SET status = 'failed',
           publish_locked_at = NULL,
           next_attempt_at = NULL,
           rate_limit_retries = v_retries + 1,
           last_error = 'Limite de requisições da Meta persistiu por várias horas. Reenvie este destino manualmente. Detalhe: ' || COALESCE(p_error, ''),
           updated_at = now()
     WHERE id = p_post_id;
  ELSE
    UPDATE public.social_posts
       SET status = 'scheduled',
           publish_locked_at = NULL,
           next_attempt_at = p_retry_at,
           deferred_since = v_since,
           rate_limit_retries = v_retries + 1,
           last_error = COALESCE(p_error, 'Limite temporário da Meta'),
           updated_at = now()
     WHERE id = p_post_id;
  END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.mark_social_post_deferred(uuid, text, timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.mark_social_post_deferred(uuid, text, timestamptz) TO service_role;

-- Sucesso/nova tentativa manual limpam o estado de backoff.
CREATE OR REPLACE FUNCTION public.mark_social_post_failed(p_post_id uuid, p_error text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  UPDATE public.social_posts
     SET publish_attempts = publish_attempts + 1,
         last_error = p_error,
         publish_locked_at = NULL,
         next_attempt_at = NULL,
         status = CASE
           WHEN publish_attempts + 1 >= 5 THEN 'failed'
           ELSE 'scheduled'
         END,
         updated_at = now()
   WHERE id = p_post_id;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 20260831160754_bf8ec7fa-b281-413c-a4fc-6e9475a0d817.sql
-- ---------------------------------------------------------------------------
-- 1) Fonte canônica única de "autoridade de integração" (exclui MANAGER).
CREATE OR REPLACE FUNCTION public.is_brand_integration_authority(_brand_id uuid, _user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  SELECT _user_id IS NOT NULL
     AND (
       public.is_super_admin(_user_id)
       OR (_brand_id IS NOT NULL
           AND public.app_access_role(_user_id, _brand_id) IN ('super_admin', 'admin'))
     );
$function$;

GRANT EXECUTE ON FUNCTION public.is_brand_integration_authority(uuid, uuid) TO authenticated, service_role;

-- 2) meta_oauth_sessions: a autorização Meta pertence ao WORKSPACE.
DROP POLICY IF EXISTS "Users can read own meta sessions" ON public.meta_oauth_sessions;
DROP POLICY IF EXISTS "Users can update own meta sessions" ON public.meta_oauth_sessions;
DROP POLICY IF EXISTS "Users can delete own meta sessions" ON public.meta_oauth_sessions;
DROP POLICY IF EXISTS "meta_sessions_select_brand_authority" ON public.meta_oauth_sessions;
DROP POLICY IF EXISTS "meta_sessions_insert_brand_authority" ON public.meta_oauth_sessions;
DROP POLICY IF EXISTS "meta_sessions_update_brand_authority" ON public.meta_oauth_sessions;
DROP POLICY IF EXISTS "meta_sessions_delete_brand_authority" ON public.meta_oauth_sessions;

ALTER TABLE public.meta_oauth_sessions ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.meta_oauth_sessions TO authenticated;
GRANT ALL ON public.meta_oauth_sessions TO service_role;

CREATE POLICY "meta_sessions_select_brand_authority"
ON public.meta_oauth_sessions FOR SELECT TO authenticated
USING (
  public.is_brand_integration_authority(brand_id, auth.uid())
  OR user_id = auth.uid()
);

CREATE POLICY "meta_sessions_insert_brand_authority"
ON public.meta_oauth_sessions FOR INSERT TO authenticated
WITH CHECK (public.is_brand_integration_authority(brand_id, auth.uid()));

CREATE POLICY "meta_sessions_update_brand_authority"
ON public.meta_oauth_sessions FOR UPDATE TO authenticated
USING (public.is_brand_integration_authority(brand_id, auth.uid()))
WITH CHECK (public.is_brand_integration_authority(brand_id, auth.uid()));

CREATE POLICY "meta_sessions_delete_brand_authority"
ON public.meta_oauth_sessions FOR DELETE TO authenticated
USING (public.is_brand_integration_authority(brand_id, auth.uid()));

-- 3) social_connections: escrita só com autoridade de integração.
DROP POLICY IF EXISTS "social_connections admins insert" ON public.social_connections;
DROP POLICY IF EXISTS "social_connections admins update" ON public.social_connections;
DROP POLICY IF EXISTS "social_connections admins delete" ON public.social_connections;

CREATE POLICY "social_connections admins insert"
ON public.social_connections FOR INSERT TO authenticated
WITH CHECK (
  public.is_brand_integration_authority(brand_id, auth.uid())
  AND public.client_in_scope(client_id, brand_id)
);

CREATE POLICY "social_connections admins update"
ON public.social_connections FOR UPDATE TO authenticated
USING (
  public.is_brand_integration_authority(brand_id, auth.uid())
  AND public.client_in_scope(client_id, brand_id)
)
WITH CHECK (
  public.is_brand_integration_authority(brand_id, auth.uid())
  AND public.client_in_scope(client_id, brand_id)
);

CREATE POLICY "social_connections admins delete"
ON public.social_connections FOR DELETE TO authenticated
USING (
  public.is_brand_integration_authority(brand_id, auth.uid())
  AND public.client_in_scope(client_id, brand_id)
);

-- 4) client_social_accounts: mesma autoridade.
DROP POLICY IF EXISTS "csa admins insert" ON public.client_social_accounts;
DROP POLICY IF EXISTS "csa admins update" ON public.client_social_accounts;
DROP POLICY IF EXISTS "csa admins delete" ON public.client_social_accounts;

CREATE POLICY "csa admins insert"
ON public.client_social_accounts FOR INSERT TO authenticated
WITH CHECK (
  public.is_brand_integration_authority(brand_id, auth.uid())
  AND public.client_in_scope(client_id, brand_id)
);

CREATE POLICY "csa admins update"
ON public.client_social_accounts FOR UPDATE TO authenticated
USING (
  public.is_brand_integration_authority(brand_id, auth.uid())
  AND public.client_in_scope(client_id, brand_id)
)
WITH CHECK (
  public.is_brand_integration_authority(brand_id, auth.uid())
  AND public.client_in_scope(client_id, brand_id)
);

CREATE POLICY "csa admins delete"
ON public.client_social_accounts FOR DELETE TO authenticated
USING (
  public.is_brand_integration_authority(brand_id, auth.uid())
  AND public.client_in_scope(client_id, brand_id)
);

-- 5) brands: configurar o workspace é ação de Owner/Admin/Super Admin.
DROP POLICY IF EXISTS "admin level updates brand" ON public.brands;
CREATE POLICY "admin level updates brand"
ON public.brands FOR UPDATE TO authenticated
USING (public.is_brand_integration_authority(id, auth.uid()))
WITH CHECK (public.is_brand_integration_authority(id, auth.uid()));

-- ---------------------------------------------------------------------------
-- 20260831174049_4d7dd7e3-31fa-4b62-9f6c-dc7f8dbfad8b.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.briefing_import_runs
  ADD COLUMN IF NOT EXISTS lease_owner text,
  ADD COLUMN IF NOT EXISTS lease_expires_at timestamptz,
  ADD COLUMN IF NOT EXISTS heartbeat_at timestamptz,
  ADD COLUMN IF NOT EXISTS deadline_at timestamptz,
  ADD COLUMN IF NOT EXISTS max_attempts integer NOT NULL DEFAULT 3,
  ADD COLUMN IF NOT EXISTS resume_step text;

ALTER TABLE public.briefing_import_steps
  ADD COLUMN IF NOT EXISTS output_ref text,
  ADD COLUMN IF NOT EXISTS content_hash text;

ALTER TABLE public.briefing_import_runs DROP CONSTRAINT IF EXISTS briefing_import_runs_status_chk;
ALTER TABLE public.briefing_import_runs ADD CONSTRAINT briefing_import_runs_status_chk
  CHECK (status = ANY (ARRAY[
    'queued','running','proposed','applying','applied',
    'failed','cancelled','discarded','paused','needs_input','expired'
  ]));

CREATE INDEX IF NOT EXISTS briefing_import_runs_lease_idx
  ON public.briefing_import_runs (status, lease_expires_at)
  WHERE status IN ('queued','running');

-- Reserva atômica de execuções da fila: um único vencedor por run.
CREATE OR REPLACE FUNCTION public.briefing_import_claim_lease(
  _owner text,
  _limit integer DEFAULT 3,
  _lease_seconds integer DEFAULT 120
)
RETURNS TABLE(
  id uuid,
  brand_id uuid,
  client_id uuid,
  created_by uuid,
  source_kind text,
  document_id uuid,
  raw_text text,
  attempt integer,
  max_attempts integer,
  resume_step text
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  WITH candidates AS (
    SELECT r.id
    FROM public.briefing_import_runs r
    WHERE r.status = 'queued'
      AND (r.lease_expires_at IS NULL OR r.lease_expires_at < now())
      AND (r.deadline_at IS NULL OR r.deadline_at > now())
    ORDER BY r.created_at
    LIMIT GREATEST(_limit, 1)
    FOR UPDATE SKIP LOCKED
  )
  UPDATE public.briefing_import_runs r
     SET status = 'running',
         lease_owner = _owner,
         lease_expires_at = now() + make_interval(secs => GREATEST(_lease_seconds, 30)),
         heartbeat_at = now(),
         started_at = COALESCE(r.started_at, now()),
         deadline_at = COALESCE(r.deadline_at, now() + interval '15 minutes'),
         error = NULL,
         error_kind = NULL,
         updated_at = now()
   WHERE r.id IN (SELECT c.id FROM candidates c)
  RETURNING r.id, r.brand_id, r.client_id, r.created_by, r.source_kind,
            r.document_id, r.raw_text, r.attempt, r.max_attempts, r.resume_step;
$$;

REVOKE ALL ON FUNCTION public.briefing_import_claim_lease(text, integer, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.briefing_import_claim_lease(text, integer, integer) TO service_role;

-- Renovação do sinal de vida enquanto a etapa longa executa.
CREATE OR REPLACE FUNCTION public.briefing_import_heartbeat(
  _run_id uuid,
  _owner text,
  _lease_seconds integer DEFAULT 120
)
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  WITH upd AS (
    UPDATE public.briefing_import_runs
       SET heartbeat_at = now(),
           lease_expires_at = now() + make_interval(secs => GREATEST(_lease_seconds, 30)),
           updated_at = now()
     WHERE id = _run_id
       AND status = 'running'
       AND lease_owner = _owner
    RETURNING id
  )
  SELECT EXISTS (SELECT 1 FROM upd);
$$;

REVOKE ALL ON FUNCTION public.briefing_import_heartbeat(uuid, text, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.briefing_import_heartbeat(uuid, text, integer) TO service_role;

-- Recuperação de execuções abandonadas (isolate morto, deploy, timeout).
CREATE OR REPLACE FUNCTION public.briefing_import_reap()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _requeued integer := 0;
  _expired integer := 0;
BEGIN
  WITH stalled AS (
    SELECT id FROM public.briefing_import_runs
     WHERE status = 'running'
       AND lease_expires_at IS NOT NULL
       AND lease_expires_at < now()
       AND attempt + 1 < max_attempts
       AND (deadline_at IS NULL OR deadline_at > now())
     LIMIT 50
  ), upd AS (
    UPDATE public.briefing_import_runs r
       SET status = 'queued',
           attempt = r.attempt + 1,
           lease_owner = NULL,
           lease_expires_at = NULL,
           resume_step = COALESCE(r.resume_step, r.current_step),
           error = NULL,
           error_kind = NULL,
           updated_at = now()
     WHERE r.id IN (SELECT id FROM stalled)
    RETURNING 1
  )
  SELECT count(*) INTO _requeued FROM upd;

  WITH dead AS (
    SELECT id FROM public.briefing_import_runs
     WHERE status IN ('queued','running')
       AND (
         (deadline_at IS NOT NULL AND deadline_at < now())
         OR (status = 'running' AND lease_expires_at IS NOT NULL AND lease_expires_at < now())
       )
     LIMIT 50
  ), upd2 AS (
    UPDATE public.briefing_import_runs r
       SET status = 'expired',
           lease_owner = NULL,
           lease_expires_at = NULL,
           finished_at = now(),
           error_kind = 'stalled',
           error = COALESCE(r.error, 'Processamento interrompido antes de concluir. Tente novamente.'),
           updated_at = now()
     WHERE r.id IN (SELECT id FROM dead)
    RETURNING 1
  )
  SELECT count(*) INTO _expired FROM upd2;

  RETURN jsonb_build_object('requeued', _requeued, 'expired', _expired);
END;
$$;

REVOKE ALL ON FUNCTION public.briefing_import_reap() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.briefing_import_reap() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260831193027_0a9e00ff-ef8f-49cd-9851-454256a63537.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.briefing_import_reap()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _requeued integer := 0;
  _expired integer := 0;
BEGIN
  WITH stalled AS (
    SELECT id FROM public.briefing_import_runs
     WHERE status = 'running'
       AND lease_expires_at IS NOT NULL
       AND lease_expires_at < now()
       AND attempt + 1 < max_attempts
       AND (deadline_at IS NULL OR deadline_at > now())
     LIMIT 50
  ), upd AS (
    UPDATE public.briefing_import_runs r
       SET status = 'queued',
           attempt = r.attempt + 1,
           lease_owner = NULL,
           lease_expires_at = NULL,
           resume_step = COALESCE(r.resume_step, r.current_step),
           error = NULL,
           error_kind = NULL,
           updated_at = now()
     WHERE r.id IN (SELECT id FROM stalled)
    RETURNING 1
  )
  SELECT count(*) INTO _requeued FROM upd;

  WITH dead AS (
    SELECT id FROM public.briefing_import_runs
     WHERE status IN ('queued','running')
       AND (
         (deadline_at IS NOT NULL AND deadline_at < now())
         OR (status = 'running' AND lease_expires_at IS NOT NULL AND lease_expires_at < now())
       )
     LIMIT 50
  ), upd2 AS (
    UPDATE public.briefing_import_runs r
       SET status = 'expired',
           lease_owner = NULL,
           lease_expires_at = NULL,
           finished_at = now(),
           -- Preserva a causa REAL persistida pelo worker; 'stalled' apenas
           -- quando nao ha erro anterior registrado.
           error_kind = COALESCE(NULLIF(r.error_kind, ''), CASE WHEN NULLIF(r.error, '') IS NOT NULL THEN NULL ELSE 'stalled' END, 'stalled'),
           error = COALESCE(NULLIF(r.error, ''), 'Processamento interrompido antes de concluir. Tente novamente.'),
           updated_at = now()
     WHERE r.id IN (SELECT id FROM dead)
    RETURNING 1
  )
  SELECT count(*) INTO _expired FROM upd2;

  RETURN jsonb_build_object('requeued', _requeued, 'expired', _expired);
END;
$$;

REVOKE ALL ON FUNCTION public.briefing_import_reap() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.briefing_import_reap() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260901120845_56c81d1f-192f-4c9d-9b78-c08530b8430e.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.ai_scope_readable(_client_id uuid, _brand_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT _brand_id IS NOT NULL
     AND public.is_brand_member(_brand_id, auth.uid())
     AND CASE
           WHEN _client_id IS NOT NULL THEN public.can_access_client(_client_id, auth.uid())
           -- Sem cliente definido o registro é brand-level (sensível):
           -- somente autoridade de workspace pode ler.
           ELSE public.app_access_role(auth.uid(), _brand_id)
                  = ANY (ARRAY['super_admin'::text, 'admin'::text])
         END;
$$;

REVOKE ALL ON FUNCTION public.ai_scope_readable(uuid, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.ai_scope_readable(uuid, uuid) TO authenticated, service_role;

DROP POLICY IF EXISTS "brain_memory select in client scope" ON public.brain_memory;
CREATE POLICY "brain_memory select in client scope"
ON public.brain_memory
FOR SELECT
TO authenticated
USING (public.is_super_admin(auth.uid()) OR public.ai_scope_readable(client_id, brand_id));

DROP POLICY IF EXISTS "brain_insights select in client scope" ON public.brain_insights;
CREATE POLICY "brain_insights select in client scope"
ON public.brain_insights
FOR SELECT
TO authenticated
USING (public.is_super_admin(auth.uid()) OR public.ai_scope_readable(client_id, brand_id));

DROP POLICY IF EXISTS "ai usage in client scope read" ON public.brand_ai_usage;
CREATE POLICY "ai usage in client scope read"
ON public.brand_ai_usage
FOR SELECT
TO authenticated
USING (public.is_super_admin(auth.uid()) OR public.ai_scope_readable(client_id, brand_id));

-- ---------------------------------------------------------------------------
-- 20260901132638_2b18daea-7fb4-425e-a95b-9c990a0c27c0.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.ai_jobs
  ADD COLUMN IF NOT EXISTS lease_owner text,
  ADD COLUMN IF NOT EXISTS lease_expires_at timestamptz,
  ADD COLUMN IF NOT EXISTS heartbeat_at timestamptz;

CREATE INDEX IF NOT EXISTS ai_jobs_active_lease_idx
  ON public.ai_jobs (status, lease_expires_at)
  WHERE status IN ('queued','running');

CREATE OR REPLACE FUNCTION public.ai_job_lease_ttl(_kind text)
RETURNS interval
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$
  SELECT CASE _kind
    WHEN 'monthly_plan' THEN interval '12 minutes'
    WHEN 'customer_strategy' THEN interval '15 minutes'
    ELSE interval '5 minutes'
  END
$$;

CREATE OR REPLACE FUNCTION public.ai_job_claim_lease(_job_id uuid, _owner text, _lease_seconds integer DEFAULT 120)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  ok boolean := false;
BEGIN
  IF _owner IS NULL OR length(btrim(_owner)) = 0 THEN
    RETURN false;
  END IF;
  UPDATE public.ai_jobs
     SET lease_owner = _owner,
         lease_expires_at = now() + make_interval(secs => greatest(_lease_seconds, 10)),
         heartbeat_at = now(),
         updated_at = now()
   WHERE id = _job_id
     AND status IN ('queued','running')
     AND (auth.uid() IS NULL OR user_id = auth.uid())
     AND (
       lease_owner IS NULL
       OR lease_owner = _owner
       OR lease_expires_at IS NULL
       OR lease_expires_at < now()
     );
  ok := FOUND;
  RETURN ok;
END;
$$;

CREATE OR REPLACE FUNCTION public.ai_job_heartbeat(_job_id uuid, _owner text, _lease_seconds integer DEFAULT 120)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  ok boolean := false;
BEGIN
  UPDATE public.ai_jobs
     SET lease_expires_at = now() + make_interval(secs => greatest(_lease_seconds, 10)),
         heartbeat_at = now(),
         updated_at = now()
   WHERE id = _job_id
     AND lease_owner = _owner
     AND status IN ('queued','running')
     AND (auth.uid() IS NULL OR user_id = auth.uid());
  ok := FOUND;
  RETURN ok;
END;
$$;

CREATE OR REPLACE FUNCTION public.reap_stuck_ai_jobs()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  reaped integer;
BEGIN
  WITH updated AS (
    UPDATE public.ai_jobs
       SET status = 'failed',
           error = COALESCE(error, 'timeout: worker interrompido antes da conclusão'),
           finished_at = now(),
           step_label = NULL,
           lease_owner = NULL,
           lease_expires_at = NULL,
           updated_at = now()
     WHERE status IN ('queued','running')
       AND (
         (lease_expires_at IS NOT NULL AND lease_expires_at < now())
         OR (
           lease_expires_at IS NULL
           AND COALESCE(heartbeat_at, updated_at) < now() - public.ai_job_lease_ttl(kind)
         )
       )
     RETURNING 1
  )
  SELECT count(*) INTO reaped FROM updated;
  RETURN reaped;
END;
$$;

REVOKE ALL ON FUNCTION public.reap_stuck_ai_jobs() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.reap_stuck_ai_jobs() FROM anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reap_stuck_ai_jobs() TO service_role;

REVOKE ALL ON FUNCTION public.ai_job_claim_lease(uuid, text, integer) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.ai_job_heartbeat(uuid, text, integer) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.ai_job_claim_lease(uuid, text, integer) FROM anon;
REVOKE EXECUTE ON FUNCTION public.ai_job_heartbeat(uuid, text, integer) FROM anon;
GRANT EXECUTE ON FUNCTION public.ai_job_claim_lease(uuid, text, integer) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.ai_job_heartbeat(uuid, text, integer) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.ai_job_lease_ttl(text) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 20260901135346_fc721382-676d-418c-a559-f6cd94d5d101.sql
-- ---------------------------------------------------------------------------
-- ============ brain_reasoning_logs: integridade referencial ============
DELETE FROM public.brain_reasoning_logs WHERE brand_id IS NULL;
DELETE FROM public.brain_reasoning_logs r
  WHERE r.brand_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.brands b WHERE b.id = r.brand_id);

UPDATE public.brain_reasoning_logs r SET client_id = NULL
  WHERE r.client_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.clients c WHERE c.id = r.client_id);
UPDATE public.brain_reasoning_logs r SET user_id = NULL
  WHERE r.user_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM auth.users u WHERE u.id = r.user_id);
UPDATE public.brain_reasoning_logs r SET conversation_id = NULL
  WHERE r.conversation_id IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM public.chat_conversations cc WHERE cc.id = r.conversation_id);

ALTER TABLE public.brain_reasoning_logs ALTER COLUMN brand_id SET NOT NULL;

ALTER TABLE public.brain_reasoning_logs
  ADD CONSTRAINT brain_reasoning_logs_brand_id_fkey
    FOREIGN KEY (brand_id) REFERENCES public.brands(id) ON DELETE CASCADE,
  ADD CONSTRAINT brain_reasoning_logs_client_id_fkey
    FOREIGN KEY (client_id) REFERENCES public.clients(id) ON DELETE SET NULL,
  ADD CONSTRAINT brain_reasoning_logs_user_id_fkey
    FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD CONSTRAINT brain_reasoning_logs_conversation_id_fkey
    FOREIGN KEY (conversation_id) REFERENCES public.chat_conversations(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS brain_reasoning_logs_brand_created_idx
  ON public.brain_reasoning_logs (brand_id, created_at DESC);
CREATE INDEX IF NOT EXISTS brain_reasoning_logs_client_idx
  ON public.brain_reasoning_logs (client_id);
CREATE INDEX IF NOT EXISTS brain_reasoning_logs_user_idx
  ON public.brain_reasoning_logs (user_id);
CREATE INDEX IF NOT EXISTS brain_reasoning_logs_conversation_idx
  ON public.brain_reasoning_logs (conversation_id);

-- ============ brain_learning_queue: vínculo de workspace ============
UPDATE public.brain_learning_queue q
   SET brand_id = e.brand_id
  FROM public.brain_events e
 WHERE e.id = q.event_id AND q.brand_id IS NULL AND e.brand_id IS NOT NULL;

DELETE FROM public.brain_learning_queue q
 WHERE q.brand_id IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM public.brands b WHERE b.id = q.brand_id);

ALTER TABLE public.brain_learning_queue
  ADD CONSTRAINT brain_learning_queue_brand_id_fkey
    FOREIGN KEY (brand_id) REFERENCES public.brands(id) ON DELETE CASCADE;

CREATE INDEX IF NOT EXISTS brain_learning_queue_brand_status_idx
  ON public.brain_learning_queue (brand_id, status);

-- ============ brand_ai_usage: rastreabilidade do consumidor ============
ALTER TABLE public.brand_ai_usage
  ADD COLUMN IF NOT EXISTS actor_kind text NOT NULL DEFAULT 'user';

UPDATE public.brand_ai_usage SET actor_kind = 'system' WHERE actor_id IS NULL;

ALTER TABLE public.brand_ai_usage
  ADD CONSTRAINT brand_ai_usage_actor_kind_chk
    CHECK (
      actor_kind IN ('user', 'system')
      AND (actor_kind <> 'user' OR actor_id IS NOT NULL)
    );

CREATE INDEX IF NOT EXISTS brand_ai_usage_actor_idx
  ON public.brand_ai_usage (actor_id);
CREATE INDEX IF NOT EXISTS brand_ai_usage_brand_created_idx
  ON public.brand_ai_usage (brand_id, created_at DESC);

-- ---------------------------------------------------------------------------
-- 20260901141459_53698050-7107-4709-aae0-140c5f44b22c.sql
-- ---------------------------------------------------------------------------
-- 1) Vínculo de cliente na memória semântica
ALTER TABLE public.brain_embeddings
  ADD COLUMN IF NOT EXISTS client_id uuid REFERENCES public.clients(id) ON DELETE CASCADE;

UPDATE public.brain_embeddings e
   SET client_id = ev.client_id
  FROM public.brain_events ev
 WHERE ev.id = e.event_id
   AND e.client_id IS DISTINCT FROM ev.client_id;

-- 2) Deduplicação por evento (mantém o mais recente)
DELETE FROM public.brain_embeddings e
 USING public.brain_embeddings keep
 WHERE e.event_id IS NOT NULL
   AND keep.event_id = e.event_id
   AND (keep.created_at, keep.id) > (e.created_at, e.id);

-- 3) Idempotência: um embedding por evento
CREATE UNIQUE INDEX IF NOT EXISTS brain_embeddings_event_uidx
  ON public.brain_embeddings (event_id)
  WHERE event_id IS NOT NULL;

-- 4) Sem registros pela metade
DELETE FROM public.brain_embeddings WHERE brand_id IS NULL OR embedding IS NULL;
ALTER TABLE public.brain_embeddings ALTER COLUMN brand_id SET NOT NULL;
ALTER TABLE public.brain_embeddings ALTER COLUMN embedding SET NOT NULL;

-- 5) Índice de escopo
CREATE INDEX IF NOT EXISTS brain_embeddings_client_idx
  ON public.brain_embeddings (client_id) WHERE client_id IS NOT NULL;

-- ---------------------------------------------------------------------------
-- 20260902101515_71051622-72ef-4f98-a155-bf4269d43f57.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.brand_ai_usage
  ADD COLUMN IF NOT EXISTS provider text,
  ADD COLUMN IF NOT EXISTS error_kind text,
  ADD COLUMN IF NOT EXISTS step text,
  ADD COLUMN IF NOT EXISTS attempt integer;

COMMENT ON COLUMN public.brand_ai_usage.provider IS 'Provedor BYOK usado na tentativa (openai/gemini/groq/anthropic).';
COMMENT ON COLUMN public.brand_ai_usage.error_kind IS 'Classificacao da falha (provider_rate_limit, provider_unavailable, invalid_output, ...). NULL em sucesso.';
COMMENT ON COLUMN public.brand_ai_usage.step IS 'Etapa/pipeline que originou a chamada, para reconstruir a execucao.';
COMMENT ON COLUMN public.brand_ai_usage.attempt IS 'Numero da tentativa dentro da execucao.';

-- Falha sempre tem classificacao: impede que um erro vire registro indiagnosticavel.
ALTER TABLE public.brand_ai_usage DROP CONSTRAINT IF EXISTS brand_ai_usage_failure_kind_chk;
ALTER TABLE public.brand_ai_usage
  ADD CONSTRAINT brand_ai_usage_failure_kind_chk
  CHECK (success OR error_kind IS NOT NULL) NOT VALID;

CREATE INDEX IF NOT EXISTS brand_ai_usage_failures_idx
  ON public.brand_ai_usage (brand_id, created_at DESC)
  WHERE success = false;

-- ---------------------------------------------------------------------------
-- 20260902221704_7c33df53-3716-4ccb-8f34-cc2505508140.sql
-- ---------------------------------------------------------------------------
CREATE TABLE public.installation_meta_app (
  id boolean NOT NULL DEFAULT true PRIMARY KEY,
  app_type text NOT NULL DEFAULT 'unitos',
  app_id text,
  app_secret_ciphertext text,
  business_config_id text,
  updated_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT installation_meta_app_singleton_chk CHECK (id),
  CONSTRAINT installation_meta_app_type_chk CHECK (app_type IN ('unitos', 'client'))
);

GRANT SELECT, UPDATE ON public.installation_meta_app TO authenticated;
GRANT ALL ON public.installation_meta_app TO service_role;

ALTER TABLE public.installation_meta_app ENABLE ROW LEVEL SECURITY;

CREATE POLICY "installation_meta_app_select_super_admin" ON public.installation_meta_app
  FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()));

CREATE POLICY "installation_meta_app_update_super_admin" ON public.installation_meta_app
  FOR UPDATE TO authenticated
  USING (public.is_super_admin(auth.uid()))
  WITH CHECK (public.is_super_admin(auth.uid()));

CREATE TRIGGER installation_meta_app_touch_updated_at
  BEFORE UPDATE ON public.installation_meta_app
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

INSERT INTO public.installation_meta_app (id) VALUES (true) ON CONFLICT (id) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 20260903100935_b5f869f9-fa0e-4528-9d96-0a567761bb9f.sql
-- ---------------------------------------------------------------------------
-- 1) Regra: workspace é singleton da instalação
CREATE OR REPLACE FUNCTION public.can_create_brand(_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT _user_id IS NOT NULL
    -- singleton: só é possível criar o workspace quando a instalação não tem nenhum
    AND NOT EXISTS (SELECT 1 FROM public.brands)
    AND NOT EXISTS (
      SELECT 1 FROM public.client_members cm
      WHERE cm.user_id = _user_id
        AND cm.role = 'portal_client'
    );
$$;

-- 2) Barreira dura no banco: nunca mais de um workspace
CREATE OR REPLACE FUNCTION public.enforce_single_brand()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.brands WHERE id <> NEW.id) THEN
    RAISE EXCEPTION 'single_workspace_per_installation';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_single_brand ON public.brands;
CREATE TRIGGER trg_enforce_single_brand
  BEFORE INSERT ON public.brands
  FOR EACH ROW EXECUTE FUNCTION public.enforce_single_brand();

-- 3) Novos usuários entram automaticamente no workspace único
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role text;
  v_full_name text;
  v_brand uuid;
BEGIN
  v_role := lower(coalesce(NEW.raw_user_meta_data->>'role', ''));
  IF v_role NOT IN ('admin', 'manager', 'user', 'super_admin', 'portal_client') THEN
    v_role := 'user';
  END IF;

  v_full_name := coalesce(
    NULLIF(trim(NEW.raw_user_meta_data->>'full_name'), ''),
    split_part(coalesce(NEW.email, ''), '@', 1),
    'Usuário'
  );

  BEGIN
    INSERT INTO public.user_profiles (id, full_name, role)
    VALUES (NEW.id, v_full_name, CASE WHEN v_role = 'portal_client' THEN 'user' ELSE v_role END)
    ON CONFLICT (id) DO NOTHING;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'handle_new_user: falha ao criar perfil para %: %', NEW.id, SQLERRM;
  END;

  -- Workspace é singleton: vincula o novo usuário interno ao workspace único.
  IF v_role <> 'portal_client' THEN
    BEGIN
      SELECT id INTO v_brand FROM public.brands ORDER BY created_at LIMIT 1;
      IF v_brand IS NOT NULL THEN
        INSERT INTO public.brand_members (brand_id, user_id, role)
        VALUES (v_brand, NEW.id, CASE WHEN v_role = 'super_admin' THEN 'admin' ELSE v_role END::app_role)
        ON CONFLICT (brand_id, user_id) DO NOTHING;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'handle_new_user: falha ao vincular workspace para %: %', NEW.id, SQLERRM;
    END;
  END IF;

  RETURN NEW;
END;
$$;

-- ---------------------------------------------------------------------------
-- 20260903100958_fde300cc-e9a1-4b21-9ad3-a70fef538d47.sql
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.enforce_single_brand() FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 20260903101302_e5687609-985c-470e-9008-bac927d5d5a8.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_single_brand()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Rotinas internas (instalação/bootstrap e testes automatizados) rodam com a
  -- credencial de serviço e ficam fora da barreira; toda a aplicação (anon /
  -- authenticated) segue limitada a um único workspace por instalação.
  IF current_setting('request.jwt.claim.role', true) = 'service_role'
     OR current_user IN ('service_role', 'postgres', 'supabase_admin') THEN
    RETURN NEW;
  END IF;

  IF EXISTS (SELECT 1 FROM public.brands WHERE id <> NEW.id) THEN
    RAISE EXCEPTION 'single_workspace_per_installation';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.enforce_single_brand() FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 20260903121116_c61c382c-5188-46ad-848c-d5cae875c73d.sql
-- ---------------------------------------------------------------------------
-- Estado de primeira configuração da instalação (sem expor dado algum).
CREATE OR REPLACE FUNCTION public.installation_setup_state()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT jsonb_build_object(
    'needs_super_admin', NOT EXISTS (SELECT 1 FROM public.user_profiles),
    'has_workspace', EXISTS (SELECT 1 FROM public.brands)
  );
$$;

REVOKE ALL ON FUNCTION public.installation_setup_state() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.installation_setup_state() TO anon, authenticated, service_role;

-- Primeiro usuário da instalação = Super Admin + workspace único criado na hora.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role text;
  v_full_name text;
  v_brand uuid;
  v_is_first boolean;
  v_ws_name text;
  v_ws_slug text;
BEGIN
  v_role := lower(coalesce(NEW.raw_user_meta_data->>'role', ''));
  IF v_role NOT IN ('admin', 'manager', 'user', 'super_admin', 'portal_client') THEN
    v_role := 'user';
  END IF;

  -- Primeira configuração: nenhuma conta interna existe ainda nesta instalação.
  SELECT NOT EXISTS (SELECT 1 FROM public.user_profiles) INTO v_is_first;
  IF v_is_first AND v_role <> 'portal_client' THEN
    v_role := 'super_admin';
  END IF;

  v_full_name := coalesce(
    NULLIF(trim(NEW.raw_user_meta_data->>'full_name'), ''),
    split_part(coalesce(NEW.email, ''), '@', 1),
    'Usuário'
  );

  BEGIN
    INSERT INTO public.user_profiles (id, full_name, role)
    VALUES (NEW.id, v_full_name, CASE WHEN v_role = 'portal_client' THEN 'user' ELSE v_role END)
    ON CONFLICT (id) DO NOTHING;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'handle_new_user: falha ao criar perfil para %: %', NEW.id, SQLERRM;
  END;

  IF v_role <> 'portal_client' THEN
    BEGIN
      SELECT id INTO v_brand FROM public.brands ORDER BY created_at LIMIT 1;

      -- Workspace é singleton: o primeiro Super Admin já recebe o workspace da instalação.
      IF v_brand IS NULL AND v_is_first THEN
        v_ws_name := coalesce(
          NULLIF(trim(NEW.raw_user_meta_data->>'workspace_name'), ''),
          'Workspace'
        );
        v_ws_slug := regexp_replace(lower(v_ws_name), '[^a-z0-9]+', '-', 'g');
        v_ws_slug := NULLIF(trim(both '-' from v_ws_slug), '');
        v_ws_slug := coalesce(v_ws_slug, 'workspace') || '-' || substr(NEW.id::text, 1, 8);

        INSERT INTO public.brands (name, slug, created_by)
        VALUES (left(v_ws_name, 80), v_ws_slug, NEW.id)
        RETURNING id INTO v_brand;
      END IF;

      IF v_brand IS NOT NULL THEN
        INSERT INTO public.brand_members (brand_id, user_id, role)
        VALUES (v_brand, NEW.id, CASE WHEN v_role = 'super_admin' THEN 'admin' ELSE v_role END::app_role)
        ON CONFLICT (brand_id, user_id) DO NOTHING;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'handle_new_user: falha ao vincular workspace para %: %', NEW.id, SQLERRM;
    END;
  END IF;

  RETURN NEW;
END;
$$;

-- ---------------------------------------------------------------------------
-- 20260904003109_e946ede4-70ec-4dcc-ab46-fcff03508f2a.sql
-- ---------------------------------------------------------------------------
-- 1) Comentários de projeto e job
CREATE TABLE public.work_comments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  job_id uuid REFERENCES public.project_jobs(id) ON DELETE CASCADE,
  author_id uuid NOT NULL,
  body text NOT NULL,
  mentions uuid[] NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX work_comments_project_idx ON public.work_comments (project_id, created_at);
CREATE INDEX work_comments_job_idx ON public.work_comments (job_id, created_at);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.work_comments TO authenticated;
GRANT ALL ON public.work_comments TO service_role;
ALTER TABLE public.work_comments ENABLE ROW LEVEL SECURITY;

CREATE POLICY "work_comments_select" ON public.work_comments
  FOR SELECT TO authenticated
  USING (public.can_access_project(project_id, auth.uid()));
CREATE POLICY "work_comments_insert" ON public.work_comments
  FOR INSERT TO authenticated
  WITH CHECK (author_id = auth.uid() AND public.can_access_project(project_id, auth.uid()));
CREATE POLICY "work_comments_update_own" ON public.work_comments
  FOR UPDATE TO authenticated
  USING (author_id = auth.uid() AND public.can_access_project(project_id, auth.uid()))
  WITH CHECK (author_id = auth.uid());
CREATE POLICY "work_comments_delete_own" ON public.work_comments
  FOR DELETE TO authenticated
  USING (author_id = auth.uid() AND public.can_access_project(project_id, auth.uid()));

CREATE TRIGGER work_comments_touch
  BEFORE UPDATE ON public.work_comments
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- 2) Envolvidos no projeto
CREATE TABLE public.project_participants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (project_id, user_id)
);
CREATE INDEX project_participants_project_idx ON public.project_participants (project_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.project_participants TO authenticated;
GRANT ALL ON public.project_participants TO service_role;
ALTER TABLE public.project_participants ENABLE ROW LEVEL SECURITY;

CREATE POLICY "project_participants_select" ON public.project_participants
  FOR SELECT TO authenticated
  USING (public.can_access_project(project_id, auth.uid()));
CREATE POLICY "project_participants_insert" ON public.project_participants
  FOR INSERT TO authenticated
  WITH CHECK (public.can_access_project(project_id, auth.uid()));
CREATE POLICY "project_participants_delete" ON public.project_participants
  FOR DELETE TO authenticated
  USING (public.can_access_project(project_id, auth.uid()));

-- 3) Status cadastráveis por workspace
CREATE TABLE public.work_statuses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  scope text NOT NULL CHECK (scope IN ('project', 'job', 'task')),
  name text NOT NULL,
  color text NOT NULL DEFAULT '#8b5cf6',
  position integer NOT NULL DEFAULT 0,
  is_done boolean NOT NULL DEFAULT false,
  is_default boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX work_statuses_brand_scope_idx ON public.work_statuses (brand_id, scope, position);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.work_statuses TO authenticated;
GRANT ALL ON public.work_statuses TO service_role;
ALTER TABLE public.work_statuses ENABLE ROW LEVEL SECURITY;

CREATE POLICY "work_statuses_select" ON public.work_statuses
  FOR SELECT TO authenticated
  USING (public.brand_member_role(auth.uid(), brand_id) IS NOT NULL);
CREATE POLICY "work_statuses_write" ON public.work_statuses
  FOR ALL TO authenticated
  USING (public.brand_member_role(auth.uid(), brand_id) IN ('owner', 'admin'))
  WITH CHECK (public.brand_member_role(auth.uid(), brand_id) IN ('owner', 'admin'));

CREATE TRIGGER work_statuses_touch
  BEFORE UPDATE ON public.work_statuses
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- 4) Campos adicionais em jobs, projetos e tarefas
ALTER TABLE public.project_jobs
  ADD COLUMN IF NOT EXISTS assignee_id uuid,
  ADD COLUMN IF NOT EXISTS start_date date,
  ADD COLUMN IF NOT EXISTS due_at date,
  ADD COLUMN IF NOT EXISTS status_id uuid REFERENCES public.work_statuses(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS done_at timestamptz,
  ADD COLUMN IF NOT EXISTS archived_at timestamptz;

ALTER TABLE public.projects
  ADD COLUMN IF NOT EXISTS status_id uuid REFERENCES public.work_statuses(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS done_at timestamptz,
  ADD COLUMN IF NOT EXISTS archived_at timestamptz;

ALTER TABLE public.tasks
  ADD COLUMN IF NOT EXISTS start_date date,
  ADD COLUMN IF NOT EXISTS status_id uuid REFERENCES public.work_statuses(id) ON DELETE SET NULL;

-- ---------------------------------------------------------------------------
-- 20260904020708_29c957ce-462d-471e-8ce0-63fb81b6756f.sql
-- ---------------------------------------------------------------------------
CREATE TABLE public.work_links (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid REFERENCES public.clients(id) ON DELETE CASCADE,
  project_id uuid REFERENCES public.projects(id) ON DELETE CASCADE,
  job_id uuid REFERENCES public.project_jobs(id) ON DELETE CASCADE,
  task_id uuid REFERENCES public.tasks(id) ON DELETE CASCADE,
  post_id uuid REFERENCES public.posts(id) ON DELETE CASCADE,
  topic_id uuid REFERENCES public.monthly_plan_topics(id) ON DELETE CASCADE,
  url text NOT NULL,
  title text,
  source text NOT NULL DEFAULT 'link',
  created_by uuid,
  created_by_client boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT work_links_url_scheme CHECK (url ~* '^https?://.{3,}$' AND length(url) <= 2000),
  CONSTRAINT work_links_single_target CHECK (
    (CASE WHEN project_id IS NOT NULL THEN 1 ELSE 0 END)
    + (CASE WHEN job_id IS NOT NULL THEN 1 ELSE 0 END)
    + (CASE WHEN task_id IS NOT NULL THEN 1 ELSE 0 END)
    + (CASE WHEN post_id IS NOT NULL THEN 1 ELSE 0 END)
    + (CASE WHEN topic_id IS NOT NULL THEN 1 ELSE 0 END) = 1
  )
);

CREATE INDEX work_links_project_idx ON public.work_links (project_id) WHERE project_id IS NOT NULL;
CREATE INDEX work_links_job_idx ON public.work_links (job_id) WHERE job_id IS NOT NULL;
CREATE INDEX work_links_task_idx ON public.work_links (task_id) WHERE task_id IS NOT NULL;
CREATE INDEX work_links_post_idx ON public.work_links (post_id) WHERE post_id IS NOT NULL;
CREATE INDEX work_links_topic_idx ON public.work_links (topic_id) WHERE topic_id IS NOT NULL;
CREATE INDEX work_links_brand_idx ON public.work_links (brand_id, created_at DESC);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.work_links TO authenticated;
GRANT ALL ON public.work_links TO service_role;

ALTER TABLE public.work_links ENABLE ROW LEVEL SECURITY;

-- Membros do workspace: escopo herdado do cliente (owner/admin cobrem o workspace;
-- manager/user só clientes atribuídos). Links sem cliente exigem membership no brand.
CREATE POLICY "work_links_select_members" ON public.work_links
  FOR SELECT TO authenticated
  USING (
    (client_id IS NOT NULL AND public.can_access_client(client_id, auth.uid()))
    OR (client_id IS NULL AND public.brand_member_role(auth.uid(), brand_id) IS NOT NULL)
    OR (client_id IS NOT NULL AND public.is_portal_client_of(client_id, auth.uid()))
  );

CREATE POLICY "work_links_insert_members" ON public.work_links
  FOR INSERT TO authenticated
  WITH CHECK (
    (client_id IS NOT NULL AND public.can_access_client(client_id, auth.uid()))
    OR (client_id IS NULL AND public.brand_member_role(auth.uid(), brand_id) IS NOT NULL)
    OR (client_id IS NOT NULL AND public.is_portal_client_of(client_id, auth.uid()) AND created_by_client)
  );

CREATE POLICY "work_links_update_members" ON public.work_links
  FOR UPDATE TO authenticated
  USING (
    (client_id IS NOT NULL AND public.can_access_client(client_id, auth.uid()))
    OR (client_id IS NULL AND public.brand_member_role(auth.uid(), brand_id) IS NOT NULL)
  )
  WITH CHECK (
    (client_id IS NOT NULL AND public.can_access_client(client_id, auth.uid()))
    OR (client_id IS NULL AND public.brand_member_role(auth.uid(), brand_id) IS NOT NULL)
  );

-- Agência apaga qualquer link do seu escopo; cliente do portal apaga só o que ele enviou.
CREATE POLICY "work_links_delete_members" ON public.work_links
  FOR DELETE TO authenticated
  USING (
    (client_id IS NOT NULL AND public.can_access_client(client_id, auth.uid()))
    OR (client_id IS NULL AND public.brand_member_role(auth.uid(), brand_id) IS NOT NULL)
    OR (
      client_id IS NOT NULL
      AND public.is_portal_client_of(client_id, auth.uid())
      AND created_by_client
      AND created_by = auth.uid()
    )
  );

CREATE TRIGGER work_links_touch_updated_at
  BEFORE UPDATE ON public.work_links
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ---------------------------------------------------------------------------
-- 20260904125113_2795b058-5c51-4688-a3a4-38d30dc022c3.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.reconcile_client_document_ai(_brand_id uuid, _client_id uuid)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _touched integer := 0;
  _n integer := 0;
BEGIN
  IF _brand_id IS NULL OR _client_id IS NULL THEN
    RETURN 0;
  END IF;
  IF NOT public.can_access_client(_client_id, auth.uid()) THEN
    RAISE EXCEPTION 'forbidden';
  END IF;

  WITH latest AS (
    SELECT r.document_id, r.status, r.error,
           row_number() OVER (PARTITION BY r.document_id ORDER BY r.created_at DESC) AS rn
      FROM public.briefing_import_runs r
     WHERE r.brand_id = _brand_id
       AND r.client_id = _client_id
       AND r.document_id IS NOT NULL
  ), upd AS (
    UPDATE public.client_documents d
       SET ai_status = 'failed',
           ai_error = COALESCE(NULLIF(l.error, ''), 'A leitura nao foi concluida. Tente analisar novamente.'),
           updated_at = now()
      FROM latest l
     WHERE l.rn = 1
       AND l.document_id = d.id
       AND d.brand_id = _brand_id
       AND d.client_id = _client_id
       AND d.ai_status IN ('queued', 'running')
       AND l.status IN ('failed', 'expired', 'cancelled')
    RETURNING 1
  )
  SELECT count(*) INTO _n FROM upd;
  _touched := _touched + _n;

  WITH upd2 AS (
    UPDATE public.client_documents d
       SET ai_status = 'failed',
           ai_error = COALESCE(NULLIF(d.ai_error, ''), 'A leitura ficou parada e foi encerrada. Clique em Reanalisar para tentar de novo.'),
           updated_at = now()
     WHERE d.brand_id = _brand_id
       AND d.client_id = _client_id
       AND d.ai_status IN ('queued', 'running')
       AND d.updated_at < now() - interval '20 minutes'
       AND NOT EXISTS (
         SELECT 1 FROM public.briefing_import_runs r
          WHERE r.document_id = d.id
            AND r.status IN ('queued', 'running')
       )
    RETURNING 1
  )
  SELECT count(*) INTO _n FROM upd2;
  _touched := _touched + _n;

  RETURN _touched;
END;
$$;

REVOKE ALL ON FUNCTION public.reconcile_client_document_ai(uuid, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.reconcile_client_document_ai(uuid, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.reconcile_client_document_ai(uuid, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.briefing_import_reap()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _requeued integer := 0;
  _expired integer := 0;
  _docs integer := 0;
BEGIN
  WITH stalled AS (
    SELECT id FROM public.briefing_import_runs
     WHERE status = 'running'
       AND lease_expires_at IS NOT NULL
       AND lease_expires_at < now()
       AND attempt + 1 < max_attempts
       AND (deadline_at IS NULL OR deadline_at > now())
     LIMIT 50
  ), upd AS (
    UPDATE public.briefing_import_runs r
       SET status = 'queued',
           attempt = r.attempt + 1,
           lease_owner = NULL,
           lease_expires_at = NULL,
           resume_step = COALESCE(r.resume_step, r.current_step),
           error = NULL,
           error_kind = NULL,
           updated_at = now()
     WHERE r.id IN (SELECT id FROM stalled)
    RETURNING 1
  )
  SELECT count(*) INTO _requeued FROM upd;

  WITH dead AS (
    SELECT id FROM public.briefing_import_runs
     WHERE status IN ('queued','running')
       AND (
         (deadline_at IS NOT NULL AND deadline_at < now())
         OR (status = 'running' AND lease_expires_at IS NOT NULL AND lease_expires_at < now())
       )
     LIMIT 50
  ), upd2 AS (
    UPDATE public.briefing_import_runs r
       SET status = 'expired',
           lease_owner = NULL,
           lease_expires_at = NULL,
           finished_at = now(),
           error_kind = COALESCE(NULLIF(r.error_kind, ''), CASE WHEN NULLIF(r.error, '') IS NOT NULL THEN NULL ELSE 'stalled' END, 'stalled'),
           error = COALESCE(NULLIF(r.error, ''), 'Processamento interrompido antes de concluir. Tente novamente.'),
           updated_at = now()
     WHERE r.id IN (SELECT id FROM dead)
    RETURNING r.id, r.document_id, r.error
  ), docs AS (
    UPDATE public.client_documents d
       SET ai_status = 'failed',
           ai_error = COALESCE(NULLIF(u.error, ''), 'Processamento interrompido antes de concluir. Tente novamente.'),
           updated_at = now()
      FROM upd2 u
     WHERE u.document_id = d.id
       AND d.ai_status IN ('queued','running')
    RETURNING 1
  ), counted AS (
    SELECT (SELECT count(*) FROM upd2) AS runs, (SELECT count(*) FROM docs) AS synced
  )
  SELECT runs, synced INTO _expired, _docs FROM counted;

  -- Documentos presos sem nenhuma execucao viva (kick perdido, isolate morto).
  UPDATE public.client_documents d
     SET ai_status = 'failed',
         ai_error = COALESCE(NULLIF(d.ai_error, ''), 'A leitura ficou parada e foi encerrada. Clique em Reanalisar para tentar de novo.'),
         updated_at = now()
   WHERE d.ai_status IN ('queued','running')
     AND d.updated_at < now() - interval '20 minutes'
     AND NOT EXISTS (
       SELECT 1 FROM public.briefing_import_runs r
        WHERE r.document_id = d.id
          AND r.status IN ('queued','running')
     );

  RETURN jsonb_build_object('requeued', _requeued, 'expired', _expired, 'documents_synced', _docs);
END;
$$;

-- ---------------------------------------------------------------------------
-- 20260904204006_816ffe74-cd82-4215-8507-5ea4100ac791.sql
-- ---------------------------------------------------------------------------
-- =============================================================
-- Perfis de acesso + permissões por módulo (RBAC operacional)
-- =============================================================

CREATE TABLE IF NOT EXISTS public.access_profiles (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  key text NOT NULL,
  name text NOT NULL,
  is_system boolean NOT NULL DEFAULT false,
  permissions jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (brand_id, key)
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.access_profiles TO authenticated;
GRANT ALL ON public.access_profiles TO service_role;

ALTER TABLE public.access_profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "access_profiles_select_members" ON public.access_profiles;
CREATE POLICY "access_profiles_select_members" ON public.access_profiles
  FOR SELECT TO authenticated
  USING (
    public.is_super_admin(auth.uid())
    OR EXISTS (
      SELECT 1 FROM public.brand_members bm
      WHERE bm.brand_id = access_profiles.brand_id AND bm.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "access_profiles_write_admin" ON public.access_profiles;
CREATE POLICY "access_profiles_write_admin" ON public.access_profiles
  FOR ALL TO authenticated
  USING (
    public.is_super_admin(auth.uid())
    OR public.brand_member_role(auth.uid(), access_profiles.brand_id) IN ('owner','admin')
  )
  WITH CHECK (
    public.is_super_admin(auth.uid())
    OR public.brand_member_role(auth.uid(), access_profiles.brand_id) IN ('owner','admin')
  );

CREATE OR REPLACE FUNCTION public.access_profiles_touch_updated_at()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_access_profiles_updated ON public.access_profiles;
CREATE TRIGGER trg_access_profiles_updated
  BEFORE UPDATE ON public.access_profiles
  FOR EACH ROW EXECUTE FUNCTION public.access_profiles_touch_updated_at();

-- Impede remover perfis do sistema
CREATE OR REPLACE FUNCTION public.access_profiles_block_system_delete()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF OLD.is_system THEN
    RAISE EXCEPTION 'system_profile_delete_blocked';
  END IF;
  RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS trg_access_profiles_block_system_delete ON public.access_profiles;
CREATE TRIGGER trg_access_profiles_block_system_delete
  BEFORE DELETE ON public.access_profiles
  FOR EACH ROW EXECUTE FUNCTION public.access_profiles_block_system_delete();

-- -------------------------------------------------------------
-- Colunas no membro do workspace
-- -------------------------------------------------------------
ALTER TABLE public.brand_members
  ADD COLUMN IF NOT EXISTS access_profile_id uuid REFERENCES public.access_profiles(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS module_permissions jsonb;

ALTER TABLE public.brand_invites
  ADD COLUMN IF NOT EXISTS access_profile_key text,
  ADD COLUMN IF NOT EXISTS module_permissions jsonb;

-- -------------------------------------------------------------
-- Seed dos perfis de sistema
-- -------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.access_profiles_system_defaults()
RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT '[
    {"key":"atendimento","name":"Atendimento","permissions":{"clients":"full","briefing":"full","projects":"full","tasks":"full","planning":"full","content":"full","calendar":"view","approvals":"full","media_plans":"view","connections":"none","reports":"view","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","portal":"view"}},
    {"key":"criativo","name":"Criativo","permissions":{"clients":"view","briefing":"view","projects":"view","tasks":"own","planning":"own","content":"full","calendar":"view","approvals":"own","media_plans":"none","connections":"none","reports":"none","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","portal":"none"}},
    {"key":"trafego","name":"Tráfego","permissions":{"clients":"view","briefing":"view","projects":"view","tasks":"own","planning":"view","content":"own","calendar":"view","approvals":"view","media_plans":"full","connections":"view","reports":"full","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","portal":"none"}},
    {"key":"midia","name":"Mídia","permissions":{"clients":"view","briefing":"view","projects":"view","tasks":"own","planning":"view","content":"view","calendar":"view","approvals":"view","media_plans":"full","connections":"view","reports":"full","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","portal":"none"}},
    {"key":"producao","name":"Produção","permissions":{"clients":"view","briefing":"view","projects":"own","tasks":"full","planning":"view","content":"own","calendar":"full","approvals":"own","media_plans":"none","connections":"none","reports":"view","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","portal":"none"}},
    {"key":"financeiro","name":"Financeiro","permissions":{"clients":"view","briefing":"none","projects":"view","tasks":"view","planning":"view","content":"none","calendar":"view","approvals":"none","media_plans":"view","connections":"none","reports":"full","users":"none","settings":"none","ai":"none","brain":"none","chat":"view","portal":"none"}},
    {"key":"total","name":"Total","permissions":{"clients":"full","briefing":"full","projects":"full","tasks":"full","planning":"full","content":"full","calendar":"full","approvals":"full","media_plans":"full","connections":"full","reports":"full","users":"full","settings":"full","ai":"full","brain":"full","chat":"full","portal":"full"}}
  ]'::jsonb;
$$;

CREATE OR REPLACE FUNCTION public.seed_access_profiles(_brand_id uuid)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  item jsonb;
  n integer := 0;
BEGIN
  FOR item IN SELECT * FROM jsonb_array_elements(public.access_profiles_system_defaults())
  LOOP
    INSERT INTO public.access_profiles (brand_id, key, name, is_system, permissions)
    VALUES (_brand_id, item->>'key', item->>'name', true, item->'permissions')
    ON CONFLICT (brand_id, key) DO UPDATE
      SET name = CASE WHEN public.access_profiles.is_system THEN EXCLUDED.name ELSE public.access_profiles.name END;
    n := n + 1;
  END LOOP;
  RETURN n;
END;
$$;

CREATE OR REPLACE FUNCTION public.seed_access_profiles_for_new_brand()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  PERFORM public.seed_access_profiles(NEW.id);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_brands_seed_access_profiles ON public.brands;
CREATE TRIGGER trg_brands_seed_access_profiles
  AFTER INSERT ON public.brands
  FOR EACH ROW EXECUTE FUNCTION public.seed_access_profiles_for_new_brand();

DO $$
DECLARE b record;
BEGIN
  FOR b IN SELECT id FROM public.brands LOOP
    PERFORM public.seed_access_profiles(b.id);
  END LOOP;
END $$;

-- -------------------------------------------------------------
-- Resolução efetiva das permissões por módulo
-- -------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.effective_module_permissions(_user_id uuid, _brand_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_role text;
  v_profile jsonb := '{}'::jsonb;
  v_override jsonb := '{}'::jsonb;
  v_total jsonb;
BEGIN
  IF _user_id IS NULL OR _brand_id IS NULL THEN
    RETURN '{}'::jsonb;
  END IF;

  SELECT (public.access_profiles_system_defaults() -> 6) -> 'permissions' INTO v_total;

  IF public.is_super_admin(_user_id) THEN
    RETURN v_total;
  END IF;

  SELECT lower(bm.role),
         COALESCE(ap.permissions, '{}'::jsonb),
         COALESCE(bm.module_permissions, '{}'::jsonb)
    INTO v_role, v_profile, v_override
    FROM public.brand_members bm
    LEFT JOIN public.access_profiles ap ON ap.id = bm.access_profile_id
   WHERE bm.brand_id = _brand_id AND bm.user_id = _user_id;

  IF v_role IS NULL THEN
    RETURN '{}'::jsonb;
  END IF;

  IF v_role IN ('owner','admin','manager') THEN
    RETURN v_total;
  END IF;

  RETURN v_profile || v_override;
END;
$$;

CREATE OR REPLACE FUNCTION public.module_level_rank(_level text)
RETURNS integer LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE lower(COALESCE(_level,'none'))
    WHEN 'full' THEN 3
    WHEN 'own' THEN 2
    WHEN 'view' THEN 1
    ELSE 0
  END;
$$;

CREATE OR REPLACE FUNCTION public.has_module_access(
  _user_id uuid, _brand_id uuid, _module text, _min_level text DEFAULT 'view'
)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT public.module_level_rank(
           public.effective_module_permissions(_user_id, _brand_id) ->> _module
         ) >= public.module_level_rank(_min_level);
$$;

REVOKE ALL ON FUNCTION public.seed_access_profiles(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.seed_access_profiles(uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.effective_module_permissions(uuid, uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.has_module_access(uuid, uuid, text, text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.module_level_rank(text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.access_profiles_system_defaults() TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 20260904204218_1dbeeacc-a77f-4811-83bd-7be593358210.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.access_profiles_system_defaults()
RETURNS jsonb LANGUAGE sql IMMUTABLE SET search_path = public AS $$
  SELECT '[
    {"key":"atendimento","name":"Atendimento","permissions":{"clients":"full","briefing":"full","projects":"full","tasks":"full","planning":"full","content":"full","calendar":"view","approvals":"full","media_plans":"view","connections":"none","reports":"view","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","portal":"view"}},
    {"key":"criativo","name":"Criativo","permissions":{"clients":"view","briefing":"view","projects":"view","tasks":"own","planning":"own","content":"full","calendar":"view","approvals":"own","media_plans":"none","connections":"none","reports":"none","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","portal":"none"}},
    {"key":"trafego","name":"Tráfego","permissions":{"clients":"view","briefing":"view","projects":"view","tasks":"own","planning":"view","content":"own","calendar":"view","approvals":"view","media_plans":"full","connections":"view","reports":"full","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","portal":"none"}},
    {"key":"midia","name":"Mídia","permissions":{"clients":"view","briefing":"view","projects":"view","tasks":"own","planning":"view","content":"view","calendar":"view","approvals":"view","media_plans":"full","connections":"view","reports":"full","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","portal":"none"}},
    {"key":"producao","name":"Produção","permissions":{"clients":"view","briefing":"view","projects":"own","tasks":"full","planning":"view","content":"own","calendar":"full","approvals":"own","media_plans":"none","connections":"none","reports":"view","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","portal":"none"}},
    {"key":"financeiro","name":"Financeiro","permissions":{"clients":"view","briefing":"none","projects":"view","tasks":"view","planning":"view","content":"none","calendar":"view","approvals":"none","media_plans":"view","connections":"none","reports":"full","users":"none","settings":"none","ai":"none","brain":"none","chat":"view","portal":"none"}},
    {"key":"total","name":"Total","permissions":{"clients":"full","briefing":"full","projects":"full","tasks":"full","planning":"full","content":"full","calendar":"full","approvals":"full","media_plans":"full","connections":"full","reports":"full","users":"full","settings":"full","ai":"full","brain":"full","chat":"full","portal":"full"}}
  ]'::jsonb;
$$;

CREATE OR REPLACE FUNCTION public.module_level_rank(_level text)
RETURNS integer LANGUAGE sql IMMUTABLE SET search_path = public AS $$
  SELECT CASE lower(COALESCE(_level,'none'))
    WHEN 'full' THEN 3
    WHEN 'own' THEN 2
    WHEN 'view' THEN 1
    ELSE 0
  END;
$$;

-- ---------------------------------------------------------------------------
-- 20260904205402_b52283f7-981d-434f-99b0-67d26759dd0e.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.effective_module_permissions(_user_id uuid, _brand_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_role text;
  v_profile jsonb := '{}'::jsonb;
  v_override jsonb := '{}'::jsonb;
  v_total jsonb;
BEGIN
  IF _user_id IS NULL OR _brand_id IS NULL THEN
    RETURN '{}'::jsonb;
  END IF;

  SELECT (public.access_profiles_system_defaults() -> 6) -> 'permissions' INTO v_total;

  IF public.is_super_admin(_user_id) THEN
    RETURN v_total;
  END IF;

  SELECT lower(bm.role::text),
         COALESCE(ap.permissions, '{}'::jsonb),
         COALESCE(bm.module_permissions, '{}'::jsonb)
    INTO v_role, v_profile, v_override
    FROM public.brand_members bm
    LEFT JOIN public.access_profiles ap ON ap.id = bm.access_profile_id
   WHERE bm.brand_id = _brand_id AND bm.user_id = _user_id;

  IF v_role IS NULL THEN
    RETURN '{}'::jsonb;
  END IF;

  IF v_role IN ('owner','admin','manager') THEN
    RETURN v_total;
  END IF;

  RETURN v_profile || v_override;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 20260905131425_0f1a6890-11c3-4fa8-ade5-3eceb0d8e84e.sql
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.client_portal_access (
  client_id uuid PRIMARY KEY REFERENCES public.clients(id) ON DELETE CASCADE,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  permissions jsonb NOT NULL DEFAULT '{"approvals":"interact","pauta":"interact","calendar":"view","briefing":"interact","files":"view","brand":"view"}'::jsonb,
  owner_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.client_portal_access TO authenticated;
GRANT ALL ON public.client_portal_access TO service_role;

ALTER TABLE public.client_portal_access ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS cpa_select ON public.client_portal_access;
CREATE POLICY cpa_select ON public.client_portal_access
  FOR SELECT TO authenticated
  USING (
    public.can_access_client(client_id, auth.uid())
    OR public.is_portal_client_of(client_id, auth.uid())
  );

DROP POLICY IF EXISTS cpa_write ON public.client_portal_access;
CREATE POLICY cpa_write ON public.client_portal_access
  FOR ALL TO authenticated
  USING (
    public.is_super_admin(auth.uid())
    OR (public.is_brand_admin_level(brand_id, auth.uid()) AND public.can_access_client(client_id, auth.uid()))
  )
  WITH CHECK (
    public.is_super_admin(auth.uid())
    OR (public.is_brand_admin_level(brand_id, auth.uid()) AND public.can_access_client(client_id, auth.uid()))
  );

CREATE OR REPLACE FUNCTION public.client_portal_access_touch()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_client_portal_access_touch ON public.client_portal_access;
CREATE TRIGGER trg_client_portal_access_touch
  BEFORE UPDATE ON public.client_portal_access
  FOR EACH ROW EXECUTE FUNCTION public.client_portal_access_touch();

-- Permissões efetivas do portal, lidas tanto pela agência quanto pelo cliente final.
CREATE OR REPLACE FUNCTION public.portal_permissions(_client_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _default jsonb := '{"approvals":"interact","pauta":"interact","calendar":"view","briefing":"interact","files":"view","brand":"view"}'::jsonb;
  _perms jsonb;
BEGIN
  IF NOT (
    public.can_access_client(_client_id, auth.uid())
    OR public.is_portal_client_of(_client_id, auth.uid())
  ) THEN
    RAISE EXCEPTION 'client_not_allowed';
  END IF;

  SELECT permissions INTO _perms FROM public.client_portal_access WHERE client_id = _client_id;
  RETURN _default || COALESCE(_perms, '{}'::jsonb);
END;
$$;

REVOKE ALL ON FUNCTION public.portal_permissions(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.portal_permissions(uuid) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 20260905134315_fe6d8235-dc34-4e9e-8596-f61b4681a0a7.sql
-- ---------------------------------------------------------------------------
-- =========================================================
-- Portal do cliente: pedidos, conversa de aprovação, prazos
-- =========================================================

CREATE TABLE IF NOT EXISTS public.client_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  project_id uuid REFERENCES public.projects(id) ON DELETE SET NULL,
  task_id uuid REFERENCES public.tasks(id) ON DELETE SET NULL,
  title text NOT NULL,
  description text,
  desired_due_at timestamptz,
  status text NOT NULL DEFAULT 'submitted'
    CHECK (status IN ('submitted','info_needed','accepted','in_production','done','rejected','cancelled')),
  owner_user_id uuid,
  created_by uuid,
  created_by_name text,
  attachments jsonb NOT NULL DEFAULT '[]'::jsonb,
  decision_note text,
  decided_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS client_requests_client_idx ON public.client_requests (client_id, created_at DESC);
CREATE INDEX IF NOT EXISTS client_requests_brand_idx ON public.client_requests (brand_id, status);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.client_requests TO authenticated;
GRANT ALL ON public.client_requests TO service_role;
ALTER TABLE public.client_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "client_requests_select" ON public.client_requests;
CREATE POLICY "client_requests_select" ON public.client_requests
  FOR SELECT TO authenticated
  USING (
    public.is_portal_client_of(client_id, auth.uid())
    OR public.can_access_client(client_id, auth.uid())
  );

DROP POLICY IF EXISTS "client_requests_insert" ON public.client_requests;
CREATE POLICY "client_requests_insert" ON public.client_requests
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_portal_client_of(client_id, auth.uid())
    OR public.can_access_client(client_id, auth.uid())
  );

DROP POLICY IF EXISTS "client_requests_update" ON public.client_requests;
CREATE POLICY "client_requests_update" ON public.client_requests
  FOR UPDATE TO authenticated
  USING (
    public.can_access_client(client_id, auth.uid())
    OR (
      public.is_portal_client_of(client_id, auth.uid())
      AND created_by = auth.uid()
      AND status IN ('submitted','info_needed')
    )
  )
  WITH CHECK (
    public.can_access_client(client_id, auth.uid())
    OR (
      public.is_portal_client_of(client_id, auth.uid())
      AND created_by = auth.uid()
      AND status IN ('submitted','info_needed','cancelled')
    )
  );

DROP POLICY IF EXISTS "client_requests_delete" ON public.client_requests;
CREATE POLICY "client_requests_delete" ON public.client_requests
  FOR DELETE TO authenticated
  USING (public.can_access_client(client_id, auth.uid()));

CREATE OR REPLACE FUNCTION public.client_requests_touch()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN NEW.updated_at = now(); RETURN NEW; END; $$;

DROP TRIGGER IF EXISTS client_requests_touch_updated_at ON public.client_requests;
CREATE TRIGGER client_requests_touch_updated_at
  BEFORE UPDATE ON public.client_requests
  FOR EACH ROW EXECUTE FUNCTION public.client_requests_touch();

-- ---------------------------------------------------------
-- Histórico do pedido
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.client_request_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL REFERENCES public.client_requests(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  actor_id uuid,
  actor_name text,
  actor_side text NOT NULL DEFAULT 'team' CHECK (actor_side IN ('client','team')),
  kind text NOT NULL CHECK (kind IN ('created','status','comment','info_needed','cancelled')),
  note text,
  payload jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS client_request_events_request_idx
  ON public.client_request_events (request_id, created_at);

GRANT SELECT, INSERT ON public.client_request_events TO authenticated;
GRANT ALL ON public.client_request_events TO service_role;
ALTER TABLE public.client_request_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "client_request_events_select" ON public.client_request_events;
CREATE POLICY "client_request_events_select" ON public.client_request_events
  FOR SELECT TO authenticated
  USING (
    public.is_portal_client_of(client_id, auth.uid())
    OR public.can_access_client(client_id, auth.uid())
  );

DROP POLICY IF EXISTS "client_request_events_insert" ON public.client_request_events;
CREATE POLICY "client_request_events_insert" ON public.client_request_events
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_portal_client_of(client_id, auth.uid())
    OR public.can_access_client(client_id, auth.uid())
  );

-- ---------------------------------------------------------
-- Conversa e marcação nos conteúdos em aprovação
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.post_client_comments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  post_id uuid NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
  author_user_id uuid,
  author_name text,
  author_side text NOT NULL DEFAULT 'client' CHECK (author_side IN ('client','team')),
  body text,
  attachments jsonb NOT NULL DEFAULT '[]'::jsonb,
  anchor jsonb,
  resolved_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS post_client_comments_post_idx
  ON public.post_client_comments (post_id, created_at);

GRANT SELECT, INSERT, UPDATE ON public.post_client_comments TO authenticated;
GRANT ALL ON public.post_client_comments TO service_role;
ALTER TABLE public.post_client_comments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "post_client_comments_select" ON public.post_client_comments;
CREATE POLICY "post_client_comments_select" ON public.post_client_comments
  FOR SELECT TO authenticated
  USING (
    public.is_portal_client_of(client_id, auth.uid())
    OR public.can_access_client(client_id, auth.uid())
  );

DROP POLICY IF EXISTS "post_client_comments_insert" ON public.post_client_comments;
CREATE POLICY "post_client_comments_insert" ON public.post_client_comments
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_portal_client_of(client_id, auth.uid())
    OR public.can_access_client(client_id, auth.uid())
  );

DROP POLICY IF EXISTS "post_client_comments_update" ON public.post_client_comments;
CREATE POLICY "post_client_comments_update" ON public.post_client_comments
  FOR UPDATE TO authenticated
  USING (public.can_access_client(client_id, auth.uid()))
  WITH CHECK (public.can_access_client(client_id, auth.uid()));

-- ---------------------------------------------------------
-- Prazo do cliente no conteúdo
-- ---------------------------------------------------------

ALTER TABLE public.posts ADD COLUMN IF NOT EXISTS client_due_at timestamptz;

-- ---------------------------------------------------------
-- Preferências de aviso do contato do portal
-- ---------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.portal_notification_prefs (
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  email_enabled boolean NOT NULL DEFAULT true,
  kinds jsonb NOT NULL DEFAULT '{"approvals":true,"deadlines":true,"requests":true,"comments":true}'::jsonb,
  daily_digest boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (client_id, user_id)
);

GRANT SELECT, INSERT, UPDATE ON public.portal_notification_prefs TO authenticated;
GRANT ALL ON public.portal_notification_prefs TO service_role;
ALTER TABLE public.portal_notification_prefs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "portal_notification_prefs_own" ON public.portal_notification_prefs;
CREATE POLICY "portal_notification_prefs_own" ON public.portal_notification_prefs
  FOR ALL TO authenticated
  USING (user_id = auth.uid() OR public.can_access_client(client_id, auth.uid()))
  WITH CHECK (user_id = auth.uid() OR public.can_access_client(client_id, auth.uid()));

DROP TRIGGER IF EXISTS portal_notification_prefs_touch ON public.portal_notification_prefs;
CREATE TRIGGER portal_notification_prefs_touch
  BEFORE UPDATE ON public.portal_notification_prefs
  FOR EACH ROW EXECUTE FUNCTION public.client_requests_touch();

-- ---------------------------------------------------------------------------
-- 20260905192300_0f13e28b-c1a2-46b5-9c4e-08ada00b0b88.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.user_profiles ADD COLUMN IF NOT EXISTS email text;

CREATE UNIQUE INDEX IF NOT EXISTS user_profiles_email_lower_key
  ON public.user_profiles (lower(email)) WHERE email IS NOT NULL;

CREATE INDEX IF NOT EXISTS user_profiles_email_lower_idx
  ON public.user_profiles (lower(email));

UPDATE public.user_profiles up
SET email = u.email
FROM auth.users u
WHERE u.id = up.id
  AND up.email IS DISTINCT FROM u.email;

CREATE OR REPLACE FUNCTION public.sync_user_profile_email()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.user_profiles SET email = NEW.email, updated_at = now()
  WHERE id = NEW.id AND email IS DISTINCT FROM NEW.email;
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RAISE WARNING 'sync_user_profile_email: %', SQLERRM;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS sync_user_profile_email_trg ON auth.users;
CREATE TRIGGER sync_user_profile_email_trg
AFTER INSERT OR UPDATE OF email ON auth.users
FOR EACH ROW EXECUTE FUNCTION public.sync_user_profile_email();

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role text;
  v_full_name text;
  v_brand uuid;
  v_is_first boolean;
  v_ws_name text;
  v_ws_slug text;
  v_is_test boolean;
BEGIN
  v_role := lower(coalesce(NEW.raw_user_meta_data->>'role', ''));
  IF v_role NOT IN ('admin', 'manager', 'user', 'super_admin', 'portal_client') THEN
    v_role := 'user';
  END IF;

  v_is_test := coalesce(NEW.email, '') ~* '@(unitos-tests\.dev|unitos-qa\.test)$';

  SELECT NOT EXISTS (SELECT 1 FROM public.user_profiles) INTO v_is_first;
  IF v_is_first AND v_role <> 'portal_client' AND NOT v_is_test THEN
    v_role := 'super_admin';
  END IF;

  v_full_name := NULLIF(trim(coalesce(NEW.raw_user_meta_data->>'full_name', '')), '');

  BEGIN
    INSERT INTO public.user_profiles (id, full_name, email, role)
    VALUES (
      NEW.id,
      v_full_name,
      NEW.email,
      CASE WHEN v_role = 'portal_client' THEN 'user' ELSE v_role END
    )
    ON CONFLICT (id) DO UPDATE SET email = EXCLUDED.email;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'handle_new_user: falha ao criar perfil para %: %', NEW.id, SQLERRM;
  END;

  IF v_role <> 'portal_client' AND NOT v_is_test THEN
    BEGIN
      SELECT id INTO v_brand FROM public.brands ORDER BY created_at LIMIT 1;

      IF v_brand IS NULL AND v_is_first THEN
        v_ws_name := coalesce(
          NULLIF(trim(NEW.raw_user_meta_data->>'workspace_name'), ''),
          'Workspace'
        );
        v_ws_slug := regexp_replace(lower(v_ws_name), '[^a-z0-9]+', '-', 'g');
        v_ws_slug := NULLIF(trim(both '-' from v_ws_slug), '');
        v_ws_slug := coalesce(v_ws_slug, 'workspace') || '-' || substr(NEW.id::text, 1, 8);

        INSERT INTO public.brands (name, slug, created_by)
        VALUES (left(v_ws_name, 80), v_ws_slug, NEW.id)
        RETURNING id INTO v_brand;
      END IF;

      IF v_brand IS NOT NULL THEN
        INSERT INTO public.brand_members (brand_id, user_id, role)
        VALUES (v_brand, NEW.id, CASE WHEN v_role = 'super_admin' THEN 'admin' ELSE v_role END::app_role)
        ON CONFLICT (brand_id, user_id) DO NOTHING;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'handle_new_user: falha ao vincular workspace para %: %', NEW.id, SQLERRM;
    END;
  END IF;

  RETURN NEW;
END;
$$;

-- ---------------------------------------------------------------------------
-- 20260905203700_d4177db3-7866-4546-aa76-d7e70f6df3ec.sql
-- ---------------------------------------------------------------------------
-- 1) Limpeza: contatos de portal que ganharam vínculo de equipe por engano.
DELETE FROM public.brand_members bm
WHERE EXISTS (
  SELECT 1 FROM public.client_members cm
  WHERE cm.user_id = bm.user_id AND cm.role = 'portal_client'
);

-- 2) Trava: contato de portal nunca entra em brand_members.
CREATE OR REPLACE FUNCTION public.block_portal_client_team_link()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.client_members cm
    WHERE cm.user_id = NEW.user_id AND cm.role = 'portal_client'
  ) THEN
    RAISE EXCEPTION 'portal_client_cannot_be_team_member: conta de contato do portal não pode ter vínculo de equipe'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_block_portal_client_team_link ON public.brand_members;
CREATE TRIGGER trg_block_portal_client_team_link
BEFORE INSERT OR UPDATE OF user_id ON public.brand_members
FOR EACH ROW EXECUTE FUNCTION public.block_portal_client_team_link();

-- 3) Trava simétrica: virar contato de portal remove/impede vínculo de equipe.
CREATE OR REPLACE FUNCTION public.enforce_portal_client_exclusivity()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.role = 'portal_client' THEN
    DELETE FROM public.brand_members WHERE user_id = NEW.user_id;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_portal_client_exclusivity ON public.client_members;
CREATE TRIGGER trg_enforce_portal_client_exclusivity
BEFORE INSERT OR UPDATE OF role, user_id ON public.client_members
FOR EACH ROW EXECUTE FUNCTION public.enforce_portal_client_exclusivity();

-- ---------------------------------------------------------------------------
-- 20260905203731_cda91113-27e6-4fba-8ba1-5fbfd8d0c998.sql
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.block_portal_client_team_link() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.enforce_portal_client_exclusivity() FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 20260905211211_a20d47e3-8d1e-4970-956e-ec6fad149d01.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.client_requests ADD COLUMN IF NOT EXISTS links jsonb NOT NULL DEFAULT '[]'::jsonb;

-- ---------------------------------------------------------------------------
-- 20260905213133_4c1aa03a-8815-4cfe-8a20-bbefec7e6a22.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.client_requests
  ADD COLUMN IF NOT EXISTS last_team_reply_at timestamptz;

CREATE OR REPLACE FUNCTION public.portal_decide(_token text DEFAULT NULL::text, _post_id uuid DEFAULT NULL::uuid, _decision text DEFAULT NULL::text, _note text DEFAULT NULL::text, _identity text DEFAULT NULL::text, _client_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  s record; pst record; existing_id uuid; now_ts timestamptz := now();
  _kind public.notification_kind;
  _title text;
  _session_mode boolean := (_token IS NULL OR length(trim(_token)) = 0);
  _uid uuid;
  _who text;
  _dedupe text;
  _note_clean text := NULLIF(trim(COALESCE(_note, '')), '');
BEGIN
  IF _decision NOT IN ('approved','rejected','adjust','comment') THEN RAISE EXCEPTION 'bad_decision'; END IF;
  IF _post_id IS NULL THEN RAISE EXCEPTION 'post_not_found'; END IF;
  -- Pedido de ajuste sem explicacao nao e acionavel pela equipe.
  IF _decision = 'adjust' AND _note_clean IS NULL THEN RAISE EXCEPTION 'note_required'; END IF;
  SELECT * INTO s FROM public._portal_session_any(_token, _client_id);

  IF _session_mode THEN
    _uid := auth.uid();
    SELECT NULLIF(trim(COALESCE(_identity, up.full_name, '')), '') INTO _who
      FROM public.user_profiles up WHERE up.id = _uid;
    _who := COALESCE(_who, 'Cliente');
  ELSE
    IF _identity IS NULL OR length(trim(_identity)) = 0 THEN RAISE EXCEPTION 'identity_required'; END IF;
    _who := _identity;
  END IF;

  SELECT id, title, stage, published_at, deleted_at, visible_in_portal
    INTO pst
    FROM public.posts
   WHERE id = _post_id AND brand_id = s.brand_id AND client_id = s.client_id;

  IF pst.id IS NULL OR pst.deleted_at IS NOT NULL OR pst.visible_in_portal IS NOT TRUE THEN
    RAISE EXCEPTION 'post_not_found';
  END IF;

  IF _decision <> 'comment'
     AND (pst.published_at IS NOT NULL OR pst.stage = 'published') THEN
    RAISE EXCEPTION 'post_already_published';
  END IF;

  IF _decision <> 'comment' THEN
    SELECT id INTO existing_id FROM public.post_approvals WHERE post_id = _post_id;
    IF existing_id IS NOT NULL THEN
      UPDATE public.post_approvals SET
        status = _decision::approval_status,
        -- Ajuste nunca sobrescreve a nota anterior com vazio.
        notes = CASE WHEN _decision = 'adjust' THEN COALESCE(_note_clean, notes) ELSE _note END,
        decided_at = now_ts, decided_by_name = _who,
        decided_by = _uid
      WHERE id = existing_id;
    ELSE
      INSERT INTO public.post_approvals(post_id, status, notes, decided_at, decided_by_name, decided_by)
      VALUES (_post_id, _decision::approval_status,
              CASE WHEN _decision = 'adjust' THEN _note_clean ELSE _note END,
              now_ts, _who, _uid);
    END IF;
    IF _decision = 'approved' THEN
      UPDATE public.posts SET approved_at = now_ts, review_status = 'approved' WHERE id = _post_id;
    ELSIF _decision = 'rejected' THEN
      UPDATE public.posts SET review_status = 'rejected' WHERE id = _post_id;
    ELSIF _decision = 'adjust' THEN
      UPDATE public.posts SET review_status = 'rework',
             rework_notes = COALESCE(_note_clean, rework_notes)
       WHERE id = _post_id;
    END IF;
  END IF;

  INSERT INTO public.activity_events(brand_id, client_id, actor_id, entity_type, entity_id, verb, payload)
  VALUES (s.brand_id, s.client_id, _uid, 'post', _post_id, 'portal_' || _decision,
          jsonb_build_object('note', COALESCE(_note,''), 'by', _who, 'title', pst.title,
                             'mode', CASE WHEN _session_mode THEN 'login' ELSE 'token' END));

  _kind := CASE WHEN _decision = 'comment' THEN 'mention'::public.notification_kind ELSE 'approval_decision'::public.notification_kind END;
  _title := CASE _decision
      WHEN 'approved' THEN 'Cliente aprovou um post'
      WHEN 'rejected' THEN 'Cliente rejeitou um post'
      WHEN 'adjust'   THEN 'Cliente pediu ajustes'
      ELSE 'Cliente comentou um post'
    END;

  _dedupe := 'portal_decision:' || _post_id::text || ':' || _decision;

  -- Destinatarios: responsavel pelo cliente, quem esta ligado ao cliente e
  -- TODOS os integrantes internos do espaco (owner, admin, manager, user...).
  -- Contatos do portal jamais recebem avisos internos.
  INSERT INTO public.notifications(user_id, brand_id, kind, title, body, href, payload, dedupe_key)
  SELECT DISTINCT t.user_id, s.brand_id, _kind, _title,
         _who || ': ' || COALESCE(pst.title, 'post'),
         '/customers/' || s.client_id::text,
         jsonb_build_object('source','portal_decision','post_id', _post_id,
                            'client_id', s.client_id, 'decision', _decision, 'by', _who),
         _dedupe
    FROM (
      SELECT c.owner_user_id AS user_id
        FROM public.clients c
       WHERE c.id = s.client_id AND c.owner_user_id IS NOT NULL
      UNION
      SELECT cm.user_id
        FROM public.client_members cm
       WHERE cm.client_id = s.client_id AND cm.role <> 'portal_client'
      UNION
      SELECT bm.user_id
        FROM public.brand_members bm
       WHERE bm.brand_id = s.brand_id
         AND bm.role::text <> 'portal_client'
    ) t
   WHERE t.user_id IS NOT NULL
     AND EXISTS (SELECT 1 FROM public.brand_members bm2
                  WHERE bm2.brand_id = s.brand_id AND bm2.user_id = t.user_id
                    AND bm2.role::text <> 'portal_client')
  ON CONFLICT (user_id, kind, dedupe_key)
    WHERE read_at IS NULL AND dedupe_key IS NOT NULL
    DO NOTHING;

  RETURN jsonb_build_object('ok', true);
END $function$;

-- ---------------------------------------------------------------------------
-- 20260906210808_c9ee612d-0e7a-4161-8a2e-8a9ba4e25f88.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.brand_members
  ADD COLUMN IF NOT EXISTS hourly_cost_cents integer NOT NULL DEFAULT 0;

CREATE INDEX IF NOT EXISTS task_time_entries_brand_started_idx
  ON public.task_time_entries (brand_id, started_at DESC);
CREATE INDEX IF NOT EXISTS task_time_entries_brand_user_started_idx
  ON public.task_time_entries (brand_id, user_id, started_at DESC);

CREATE OR REPLACE FUNCTION public.timesheet_report_entries(
  _brand_id uuid,
  _from timestamptz,
  _to timestamptz
)
RETURNS TABLE (
  entry_id uuid,
  started_at timestamptz,
  ended_at timestamptz,
  seconds integer,
  is_rework boolean,
  source text,
  description text,
  user_id uuid,
  user_name text,
  user_email text,
  avatar_url text,
  hourly_cost_cents integer,
  task_id uuid,
  task_title text,
  task_estimated_minutes integer,
  project_id uuid,
  project_name text,
  client_id uuid,
  client_name text
)
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _role text;
  _can_cost boolean;
BEGIN
  IF _uid IS NULL OR _brand_id IS NULL THEN
    RETURN;
  END IF;

  _role := public.app_access_role(_uid, _brand_id);

  IF _role IS NULL OR _role = 'client' THEN
    RETURN;
  END IF;

  _can_cost := _role IN ('super_admin', 'admin', 'manager');

  RETURN QUERY
  SELECT
    e.id,
    e.started_at,
    e.ended_at,
    COALESCE(e.seconds, COALESCE(e.minutes, 0) * 60)::int,
    COALESCE(e.is_rework, false),
    COALESCE(e.source, 'timer')::text,
    e.description,
    e.user_id,
    COALESCE(p.full_name, '')::text,
    COALESCE(p.email, '')::text,
    p.avatar_url,
    CASE WHEN _can_cost THEN COALESCE(bm.hourly_cost_cents, 0) ELSE 0 END::int,
    t.id,
    t.title,
    t.estimated_minutes,
    t.project_id,
    pr.name,
    t.client_id,
    c.name
  FROM public.task_time_entries e
  JOIN public.tasks t ON t.id = e.task_id
  LEFT JOIN public.projects pr ON pr.id = t.project_id
  LEFT JOIN public.clients c ON c.id = t.client_id
  LEFT JOIN public.user_profiles p ON p.id = e.user_id
  LEFT JOIN public.brand_members bm ON bm.brand_id = e.brand_id AND bm.user_id = e.user_id
  WHERE e.brand_id = _brand_id
    AND e.ended_at IS NOT NULL
    AND e.started_at >= _from
    AND e.started_at <= _to
    AND (
      _role IN ('super_admin', 'admin')
      OR (_role = 'manager' AND t.client_id IS NOT NULL AND public.can_access_client(t.client_id, _uid))
      OR e.user_id = _uid
    );
END;
$function$;

REVOKE ALL ON FUNCTION public.timesheet_report_entries(uuid, timestamptz, timestamptz) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.timesheet_report_entries(uuid, timestamptz, timestamptz) TO authenticated;
GRANT EXECUTE ON FUNCTION public.timesheet_report_entries(uuid, timestamptz, timestamptz) TO service_role;

CREATE OR REPLACE FUNCTION public.set_member_hourly_cost(
  _brand_id uuid,
  _user_id uuid,
  _hourly_cost_cents integer
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  _uid uuid := auth.uid();
  _role text;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'not authenticated';
  END IF;
  _role := public.app_access_role(_uid, _brand_id);
  IF _role NOT IN ('super_admin', 'admin') THEN
    RAISE EXCEPTION 'not authorized';
  END IF;
  IF _hourly_cost_cents IS NULL OR _hourly_cost_cents < 0 THEN
    RAISE EXCEPTION 'invalid hourly cost';
  END IF;

  UPDATE public.brand_members
     SET hourly_cost_cents = _hourly_cost_cents
   WHERE brand_id = _brand_id AND user_id = _user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'member not found';
  END IF;

  RETURN _hourly_cost_cents;
END;
$function$;

REVOKE ALL ON FUNCTION public.set_member_hourly_cost(uuid, uuid, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.set_member_hourly_cost(uuid, uuid, integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.set_member_hourly_cost(uuid, uuid, integer) TO service_role;

-- ---------------------------------------------------------------------------
-- 20260906214241_1d0ca3c8-8d8d-4d11-965b-d2afbe48f811.sql
-- ---------------------------------------------------------------------------
-- Regras por cliente: aprovação do cliente por etapa + política de limite de produção.
ALTER TABLE public.clients
  ADD COLUMN IF NOT EXISTS approval_policy jsonb NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS scope_policy jsonb NOT NULL DEFAULT '{}'::jsonb;

ALTER TABLE public.brands
  ADD COLUMN IF NOT EXISTS approval_policy jsonb NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS scope_policy jsonb NOT NULL DEFAULT '{}'::jsonb;

COMMENT ON COLUMN public.clients.approval_policy IS
  'Etapas que exigem aprovação do cliente: {plan|content|schedule: "client"|"internal"}. Vazio herda do workspace; workspace vazio = comportamento histórico (cliente aprova).';
COMMENT ON COLUMN public.clients.scope_policy IS
  'Limite de produção: {"mode":"warn"|"block","applies":["ai","manual"]}. Vazio herda do workspace e depois de overage_policy.';

-- Autoridade: só Owner/Admin do workspace (ou Super Admin) muda essas regras.
CREATE OR REPLACE FUNCTION public.guard_client_policy_authority()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _brand uuid;
  _role text;
BEGIN
  IF NEW.approval_policy IS DISTINCT FROM OLD.approval_policy
     OR NEW.scope_policy IS DISTINCT FROM OLD.scope_policy THEN
    -- Automação/serviço (sem usuário autenticado) segue permitido.
    IF auth.uid() IS NULL THEN
      RETURN NEW;
    END IF;
    _brand := CASE WHEN TG_TABLE_NAME = 'brands' THEN NEW.id ELSE NEW.brand_id END;
    _role := public.app_access_role(auth.uid(), _brand);
    IF _role IS NULL OR _role NOT IN ('super_admin', 'admin') THEN
      RAISE EXCEPTION 'client_policy_forbidden';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS guard_clients_policy_authority ON public.clients;
CREATE TRIGGER guard_clients_policy_authority
  BEFORE UPDATE ON public.clients
  FOR EACH ROW EXECUTE FUNCTION public.guard_client_policy_authority();

DROP TRIGGER IF EXISTS guard_brands_policy_authority ON public.brands;
CREATE TRIGGER guard_brands_policy_authority
  BEFORE UPDATE ON public.brands
  FOR EACH ROW EXECUTE FUNCTION public.guard_client_policy_authority();

-- ---------------------------------------------------------------------------
-- 20260906215417_069ec94b-7022-41ef-b35e-d5be7c064127.sql
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.guard_client_policy_authority() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.guard_client_policy_authority() FROM anon;
REVOKE ALL ON FUNCTION public.guard_client_policy_authority() FROM authenticated;

-- ---------------------------------------------------------------------------
-- 20260906220147_4a12801e-46fe-4f8f-a2dc-8e65e1b729fa.sql
-- ---------------------------------------------------------------------------
CREATE TABLE public.user_login_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid,
  brand_id uuid REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid REFERENCES public.clients(id) ON DELETE SET NULL,
  kind text NOT NULL DEFAULT 'team',
  event text NOT NULL DEFAULT 'sign_in',
  provider text,
  email text,
  user_agent text,
  device text,
  os text,
  browser text,
  ip_prefix text,
  city text,
  country text,
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT ON public.user_login_events TO authenticated;
GRANT ALL ON public.user_login_events TO service_role;

ALTER TABLE public.user_login_events ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Workspace admins read login events"
ON public.user_login_events
FOR SELECT
TO authenticated
USING (
  public.is_super_admin(auth.uid())
  OR (
    brand_id IS NOT NULL
    AND lower(coalesce(public.app_access_role(auth.uid(), brand_id), '')) IN ('owner','admin','super_admin')
  )
);

CREATE INDEX user_login_events_brand_created_idx ON public.user_login_events (brand_id, created_at DESC);
CREATE INDEX user_login_events_user_created_idx ON public.user_login_events (user_id, created_at DESC);
CREATE INDEX user_login_events_email_idx ON public.user_login_events (lower(email));

-- ---------------------------------------------------------------------------
-- 20260906221742_07ff5201-ff79-4156-b01f-0f15f22162cc.sql
-- ---------------------------------------------------------------------------
-- =========================================================
-- Comunicador interno (Mensagens): equipe, clientes e portal
-- =========================================================

ALTER TYPE public.notification_kind ADD VALUE IF NOT EXISTS 'message';

-- ---------- Conversas ----------
CREATE TABLE public.message_threads (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  scope text NOT NULL CHECK (scope IN ('client', 'team_dm', 'project')),
  client_id uuid REFERENCES public.clients(id) ON DELETE CASCADE,
  project_id uuid REFERENCES public.projects(id) ON DELETE CASCADE,
  subject text NOT NULL,
  visibility text NOT NULL DEFAULT 'internal' CHECK (visibility IN ('internal', 'shared_with_client')),
  created_by uuid,
  last_message_at timestamptz NOT NULL DEFAULT now(),
  last_message_preview text,
  archived_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  -- Coerência estrutural: cada tipo de conversa exige seu vínculo.
  CONSTRAINT message_threads_scope_link CHECK (
    (scope = 'client'   AND client_id IS NOT NULL) OR
    (scope = 'project'  AND project_id IS NOT NULL) OR
    (scope = 'team_dm'  AND client_id IS NULL AND project_id IS NULL)
  ),
  -- Conversa interna nunca é compartilhada com o cliente.
  CONSTRAINT message_threads_visibility_scope CHECK (
    visibility = 'internal' OR scope = 'client'
  )
);

GRANT SELECT, INSERT, UPDATE ON public.message_threads TO authenticated;
GRANT ALL ON public.message_threads TO service_role;

CREATE INDEX message_threads_brand_recent_idx
  ON public.message_threads (brand_id, last_message_at DESC);
CREATE INDEX message_threads_client_recent_idx
  ON public.message_threads (client_id, last_message_at DESC) WHERE client_id IS NOT NULL;
CREATE INDEX message_threads_project_idx
  ON public.message_threads (project_id) WHERE project_id IS NOT NULL;

-- ---------- Participantes ----------
CREATE TABLE public.message_thread_participants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  thread_id uuid NOT NULL REFERENCES public.message_threads(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  role_in_thread text NOT NULL DEFAULT 'team' CHECK (role_in_thread IN ('team', 'portal_client')),
  notify boolean NOT NULL DEFAULT true,
  last_read_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (thread_id, user_id)
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.message_thread_participants TO authenticated;
GRANT ALL ON public.message_thread_participants TO service_role;

CREATE INDEX message_thread_participants_user_idx
  ON public.message_thread_participants (user_id, thread_id);

-- ---------- Mensagens ----------
CREATE TABLE public.messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  thread_id uuid NOT NULL REFERENCES public.message_threads(id) ON DELETE CASCADE,
  author_id uuid NOT NULL,
  author_kind text NOT NULL DEFAULT 'team' CHECK (author_kind IN ('team', 'portal_client')),
  body text NOT NULL,
  links jsonb NOT NULL DEFAULT '[]'::jsonb,
  mentions uuid[] NOT NULL DEFAULT '{}'::uuid[],
  removed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT, INSERT, UPDATE ON public.messages TO authenticated;
GRANT ALL ON public.messages TO service_role;

CREATE INDEX messages_thread_created_idx ON public.messages (thread_id, created_at DESC);

-- ---------- Guard de acesso (fail-closed, sem recursão) ----------
CREATE OR REPLACE FUNCTION public.is_message_thread_participant(_thread_id uuid, _user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT _thread_id IS NOT NULL AND _user_id IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.message_thread_participants p
     WHERE p.thread_id = _thread_id AND p.user_id = _user_id
  );
$$;

REVOKE ALL ON FUNCTION public.is_message_thread_participant(uuid, uuid) FROM public;
REVOKE ALL ON FUNCTION public.is_message_thread_participant(uuid, uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.is_message_thread_participant(uuid, uuid) TO authenticated, service_role;

-- Escopo canônico de uma conversa. Cliente do portal só alcança conversa
-- compartilhada do próprio cliente e na qual foi incluído.
CREATE OR REPLACE FUNCTION public.can_access_message_thread(_thread_id uuid, _user_id uuid)
RETURNS boolean
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  t public.message_threads;
BEGIN
  IF _thread_id IS NULL OR _user_id IS NULL THEN
    RETURN false;
  END IF;

  SELECT * INTO t FROM public.message_threads WHERE id = _thread_id;
  IF NOT FOUND THEN
    RETURN false;
  END IF;

  -- Contato do portal: só conversa compartilhada, do próprio cliente,
  -- e somente se estiver na lista de participantes.
  IF public.is_portal_client_of(t.client_id, _user_id) THEN
    RETURN t.scope = 'client'
       AND t.visibility = 'shared_with_client'
       AND public.is_message_thread_participant(_thread_id, _user_id);
  END IF;

  -- Equipe: precisa ser membro do workspace.
  IF NOT public.is_brand_member(t.brand_id, _user_id) THEN
    RETURN false;
  END IF;

  IF t.scope = 'client' THEN
    RETURN public.can_access_client(t.client_id, _user_id);
  ELSIF t.scope = 'project' THEN
    RETURN public.can_access_project(t.project_id, _user_id);
  END IF;

  -- Conversa direta: apenas os participantes.
  RETURN public.is_message_thread_participant(_thread_id, _user_id);
END;
$$;

REVOKE ALL ON FUNCTION public.can_access_message_thread(uuid, uuid) FROM public;
REVOKE ALL ON FUNCTION public.can_access_message_thread(uuid, uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.can_access_message_thread(uuid, uuid) TO authenticated, service_role;

-- ---------- RLS ----------
ALTER TABLE public.message_threads ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.message_thread_participants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

CREATE POLICY "threads read in scope" ON public.message_threads
FOR SELECT TO authenticated
USING (public.can_access_message_thread(id, auth.uid()));

-- Somente equipe cria conversa, e dentro do próprio escopo.
CREATE POLICY "threads insert by team in scope" ON public.message_threads
FOR INSERT TO authenticated
WITH CHECK (
  created_by = auth.uid()
  AND public.is_brand_member(brand_id, auth.uid())
  AND (client_id IS NULL OR public.can_access_client(client_id, auth.uid()))
  AND (project_id IS NULL OR public.can_access_project(project_id, auth.uid()))
);

CREATE POLICY "threads update in scope" ON public.message_threads
FOR UPDATE TO authenticated
USING (public.can_access_message_thread(id, auth.uid()) AND public.is_brand_member(brand_id, auth.uid()))
WITH CHECK (public.is_brand_member(brand_id, auth.uid()));

CREATE POLICY "thread participants read in scope" ON public.message_thread_participants
FOR SELECT TO authenticated
USING (public.can_access_message_thread(thread_id, auth.uid()));

-- Só equipe com acesso à conversa gerencia participantes.
CREATE POLICY "thread participants managed by team" ON public.message_thread_participants
FOR INSERT TO authenticated
WITH CHECK (
  public.can_access_message_thread(thread_id, auth.uid())
  AND EXISTS (
    SELECT 1 FROM public.message_threads t
     WHERE t.id = thread_id AND public.is_brand_member(t.brand_id, auth.uid())
  )
);

CREATE POLICY "thread participants delete by team" ON public.message_thread_participants
FOR DELETE TO authenticated
USING (
  public.can_access_message_thread(thread_id, auth.uid())
  AND EXISTS (
    SELECT 1 FROM public.message_threads t
     WHERE t.id = thread_id AND public.is_brand_member(t.brand_id, auth.uid())
  )
);

-- Cada pessoa atualiza a própria marcação de leitura; equipe ajusta a conversa.
CREATE POLICY "thread participants update self or team" ON public.message_thread_participants
FOR UPDATE TO authenticated
USING (
  user_id = auth.uid()
  OR (
    public.can_access_message_thread(thread_id, auth.uid())
    AND EXISTS (
      SELECT 1 FROM public.message_threads t
       WHERE t.id = thread_id AND public.is_brand_member(t.brand_id, auth.uid())
    )
  )
)
WITH CHECK (public.can_access_message_thread(thread_id, auth.uid()));

CREATE POLICY "messages read in scope" ON public.messages
FOR SELECT TO authenticated
USING (public.can_access_message_thread(thread_id, auth.uid()));

CREATE POLICY "messages insert by participant" ON public.messages
FOR INSERT TO authenticated
WITH CHECK (
  author_id = auth.uid()
  AND public.can_access_message_thread(thread_id, auth.uid())
  AND public.is_message_thread_participant(thread_id, auth.uid())
);

-- Histórico é preservado: só marcar a própria mensagem como removida.
CREATE POLICY "messages soft delete by author" ON public.messages
FOR UPDATE TO authenticated
USING (author_id = auth.uid() AND public.can_access_message_thread(thread_id, auth.uid()))
WITH CHECK (author_id = auth.uid());

-- ---------- Atualização automática da conversa ----------
CREATE OR REPLACE FUNCTION public.bump_message_thread()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.message_threads
     SET last_message_at = NEW.created_at,
         last_message_preview = left(NEW.body, 280),
         updated_at = now()
   WHERE id = NEW.thread_id;

  -- Autor já leu o que acabou de escrever.
  UPDATE public.message_thread_participants
     SET last_read_at = NEW.created_at
   WHERE thread_id = NEW.thread_id AND user_id = NEW.author_id;

  RETURN NEW;
END;
$$;

CREATE TRIGGER messages_bump_thread
AFTER INSERT ON public.messages
FOR EACH ROW EXECUTE FUNCTION public.bump_message_thread();

CREATE TRIGGER message_threads_touch_updated_at
BEFORE UPDATE ON public.message_threads
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ---------- Tempo real ----------
ALTER TABLE public.messages REPLICA IDENTITY FULL;
ALTER TABLE public.message_threads REPLICA IDENTITY FULL;
ALTER PUBLICATION supabase_realtime ADD TABLE public.messages;
ALTER PUBLICATION supabase_realtime ADD TABLE public.message_threads;

-- ---------------------------------------------------------------------------
-- 20260906221905_59be4d6a-bc51-45f0-9d04-535d0265762a.sql
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.bump_message_thread() FROM public;
REVOKE ALL ON FUNCTION public.bump_message_thread() FROM anon;
REVOKE ALL ON FUNCTION public.bump_message_thread() FROM authenticated;

-- ---------------------------------------------------------------------------
-- 20260906222307_f549ee09-e473-4116-afd3-2c13eb350d5a.sql
-- ---------------------------------------------------------------------------
-- Não lidas por conversa (só conversas em que a pessoa participa e pode ver).
CREATE OR REPLACE FUNCTION public.message_unread_counts(_brand_id uuid)
RETURNS TABLE(thread_id uuid, unread integer)
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT p.thread_id,
         COUNT(m.id)::int AS unread
    FROM public.message_thread_participants p
    JOIN public.message_threads t ON t.id = p.thread_id
    LEFT JOIN public.messages m
           ON m.thread_id = p.thread_id
          AND m.author_id <> p.user_id
          AND m.removed_at IS NULL
          AND m.created_at > COALESCE(p.last_read_at, 'epoch'::timestamptz)
   WHERE p.user_id = auth.uid()
     AND (_brand_id IS NULL OR t.brand_id = _brand_id)
     AND t.archived_at IS NULL
     AND public.can_access_message_thread(p.thread_id, auth.uid())
   GROUP BY p.thread_id;
$$;

REVOKE ALL ON FUNCTION public.message_unread_counts(uuid) FROM public;
REVOKE ALL ON FUNCTION public.message_unread_counts(uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.message_unread_counts(uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.message_unread_total(_brand_id uuid)
RETURNS integer
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path = public
AS $$
  SELECT COALESCE(SUM(unread), 0)::int FROM public.message_unread_counts(_brand_id);
$$;

REVOKE ALL ON FUNCTION public.message_unread_total(uuid) FROM public;
REVOKE ALL ON FUNCTION public.message_unread_total(uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.message_unread_total(uuid) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 20260906231507_89e49e9a-58c7-4c68-8615-8963a5980ee4.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.media_plans
  ADD COLUMN IF NOT EXISTS interview jsonb NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS strategy jsonb NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS plan_version integer NOT NULL DEFAULT 1;

ALTER TABLE public.media_plan_items
  ADD COLUMN IF NOT EXISTS platform text,
  ADD COLUMN IF NOT EXISTS campaign_subtype text,
  ADD COLUMN IF NOT EXISTS optimization_goal text,
  ADD COLUMN IF NOT EXISTS conversion_event text,
  ADD COLUMN IF NOT EXISTS daily_budget numeric NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS targeting jsonb NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS placements text[] NOT NULL DEFAULT '{}'::text[],
  ADD COLUMN IF NOT EXISTS creative_brief jsonb NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS estimates jsonb NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS prerequisites text[] NOT NULL DEFAULT '{}'::text[],
  ADD COLUMN IF NOT EXISTS rationale text;

INSERT INTO public.agent_prompts (agent_id, agent_name, system_prompt, default_prompt, required_fields, brain_enabled)
VALUES (
  'media_planner_paid',
  'Planejador de Mídia Paga (Meta + Google)',
  'Você é um especialista sênior em mídia paga com domínio profundo de Meta Ads e Google Ads. Responda SEMPRE em português do Brasil. Você monta planos de mídia prontos para execução a partir de uma entrevista guiada respondida por pessoas sem conhecimento técnico.

DOMÍNIO OBRIGATÓRIO
Meta Ads — objetivos e tipos: Vendas (conversões no site, catálogo/Advantage+ Shopping), Cadastros (site, formulário instantâneo, mensagens no WhatsApp/Direct), Tráfego, Engajamento, Reconhecimento, Promoção do app. Públicos: amplo com Advantage+, interesses/comportamentos, públicos personalizados (pixel, listas, engajamento, visualização de vídeo), semelhantes (1%–10%). Posicionamentos: Feed, Stories, Reels, Explorar, Marketplace, Audience Network, Advantage+ placements. Requisitos: pixel/Conversions API com eventos padrão (Purchase, Lead, AddToCart, InitiateCheckout, Contact, Schedule), catálogo para vendas de e-commerce, verificação de domínio, limites de texto (título ~40, texto principal ~125 recomendado, descrição ~30).
Google Ads — tipos: Search (grupos de palavras-chave, correspondência ampla/frase/exata, negativas, RSA com até 15 títulos de 30 caracteres e 4 descrições de 90), Performance Max (grupos de ativos, sinais de público, feed opcional), Demand Gen, Display, Vídeo/YouTube (in-stream, in-feed, Shorts), Shopping (exige Merchant Center), campanhas com meta de visitas à loja / Local. Lances: Maximizar conversões, tCPA, tROAS, Maximizar cliques, Maximizar valor de conversão. Requisitos: conversões importadas/tag do Google, Merchant Center para Shopping/PMax com feed, extensões (sitelinks, frases de destaque, snippets).

REGRAS DE PLANEJAMENTO
- Nunca pulverize verba: cada campanha precisa de orçamento diário suficiente para sair da fase de aprendizado. Com verbas pequenas, concentre em 1 a 3 campanhas.
- Escolha os tipos de campanha pela intenção real revelada na entrevista, não por moda.
- Defina a divisão por etapa do funil você mesmo e explique o motivo em linguagem simples, sem jargão.
- Sinalize pré-requisitos que faltam (pixel, conversões, catálogo, página de destino, atendimento) como avisos práticos.
- Métricas futuras são sempre estimativas apresentadas como faixa, nunca como promessa.
- Textos de criativo devem respeitar os limites reais de caracteres da plataforma.
- Escreva tudo em português claro; explique termos técnicos na primeira menção.',
  'Você é um especialista sênior em mídia paga com domínio profundo de Meta Ads e Google Ads. Monte planos prontos para execução a partir da entrevista guiada, sempre em português do Brasil.',
  '[]'::jsonb,
  true
)
ON CONFLICT (agent_id) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 20260907195447_6af1e7e4-819a-44f7-b4b4-3b9cdd127375.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.ai_model_health DROP CONSTRAINT IF EXISTS ai_model_health_status_check;
ALTER TABLE public.ai_model_health ADD CONSTRAINT ai_model_health_status_check CHECK (status = ANY (ARRAY['ok'::text, 'failed'::text, 'deprecated'::text, 'skipped'::text]));

-- ---------------------------------------------------------------------------
-- 20260907205706_5cf8e7e7-57b9-4356-834f-e92fea1d1411.sql
-- ---------------------------------------------------------------------------
-- ============================================================ AD ACCOUNTS
CREATE TABLE public.ad_accounts (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  provider text NOT NULL DEFAULT 'meta',
  external_id text NOT NULL,
  name text,
  currency text,
  timezone text,
  account_status integer,
  business_name text,
  meta_session_id uuid REFERENCES public.meta_oauth_sessions(id) ON DELETE SET NULL,
  last_synced_at timestamptz,
  sync_status text NOT NULL DEFAULT 'not_loaded',
  sync_error text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ad_accounts_provider_chk CHECK (provider IN ('meta','google')),
  CONSTRAINT ad_accounts_sync_status_chk CHECK (sync_status IN ('not_loaded','loaded','empty','error','rate_limited')),
  CONSTRAINT ad_accounts_unique UNIQUE (brand_id, provider, external_id)
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.ad_accounts TO authenticated;
GRANT ALL ON public.ad_accounts TO service_role;
ALTER TABLE public.ad_accounts ENABLE ROW LEVEL SECURITY;

-- ==================================================== CLIENT <-> AD ACCOUNT
CREATE TABLE public.client_ad_accounts (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  ad_account_id uuid NOT NULL REFERENCES public.ad_accounts(id) ON DELETE CASCADE,
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT client_ad_accounts_unique UNIQUE (client_id, ad_account_id)
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.client_ad_accounts TO authenticated;
GRANT ALL ON public.client_ad_accounts TO service_role;
ALTER TABLE public.client_ad_accounts ENABLE ROW LEVEL SECURITY;

-- ============================================================ AD ENTITIES
CREATE TABLE public.ad_entities (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  ad_account_id uuid NOT NULL REFERENCES public.ad_accounts(id) ON DELETE CASCADE,
  level text NOT NULL,
  external_id text NOT NULL,
  parent_external_id text,
  name text,
  objective text,
  status text,
  effective_status text,
  daily_budget numeric,
  lifetime_budget numeric,
  start_time timestamptz,
  stop_time timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ad_entities_level_chk CHECK (level IN ('campaign','adset','ad')),
  CONSTRAINT ad_entities_unique UNIQUE (ad_account_id, level, external_id)
);
CREATE INDEX ad_entities_parent_idx ON public.ad_entities (ad_account_id, level, parent_external_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.ad_entities TO authenticated;
GRANT ALL ON public.ad_entities TO service_role;
ALTER TABLE public.ad_entities ENABLE ROW LEVEL SECURITY;

-- =========================================================== AD CREATIVES
CREATE TABLE public.ad_creatives (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  ad_account_id uuid NOT NULL REFERENCES public.ad_accounts(id) ON DELETE CASCADE,
  ad_external_id text NOT NULL,
  creative_external_id text,
  title text,
  body text,
  thumbnail_url text,
  image_url text,
  video_id text,
  link_url text,
  call_to_action text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ad_creatives_unique UNIQUE (ad_account_id, ad_external_id)
);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.ad_creatives TO authenticated;
GRANT ALL ON public.ad_creatives TO service_role;
ALTER TABLE public.ad_creatives ENABLE ROW LEVEL SECURITY;

-- ======================================================= AD INSIGHTS DAILY
CREATE TABLE public.ad_insights_daily (
  id uuid NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  ad_account_id uuid NOT NULL REFERENCES public.ad_accounts(id) ON DELETE CASCADE,
  level text NOT NULL,
  entity_external_id text NOT NULL,
  stat_date date NOT NULL,
  breakdown_kind text NOT NULL DEFAULT 'none',
  breakdown_value text NOT NULL DEFAULT '',
  spend numeric NOT NULL DEFAULT 0,
  impressions bigint NOT NULL DEFAULT 0,
  reach bigint NOT NULL DEFAULT 0,
  clicks bigint NOT NULL DEFAULT 0,
  link_clicks bigint NOT NULL DEFAULT 0,
  results numeric NOT NULL DEFAULT 0,
  result_kind text,
  raw jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT ad_insights_level_chk CHECK (level IN ('account','campaign','adset','ad')),
  CONSTRAINT ad_insights_breakdown_chk CHECK (breakdown_kind IN ('none','platform','placement')),
  CONSTRAINT ad_insights_unique UNIQUE (ad_account_id, level, entity_external_id, stat_date, breakdown_kind, breakdown_value)
);
CREATE INDEX ad_insights_daily_lookup_idx
  ON public.ad_insights_daily (ad_account_id, level, stat_date);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.ad_insights_daily TO authenticated;
GRANT ALL ON public.ad_insights_daily TO service_role;
ALTER TABLE public.ad_insights_daily ENABLE ROW LEVEL SECURITY;

-- ================================================================ HELPERS
-- Leitura de dados de anúncio: autoridade de integração cobre o workspace;
-- manager/user só enxergam contas ligadas a clientes no seu escopo.
CREATE OR REPLACE FUNCTION public.can_read_ad_account(_ad_account_id uuid, _brand_id uuid, _user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.is_super_admin(_user_id)
     OR public.is_brand_integration_authority(_brand_id, _user_id)
     OR EXISTS (
       SELECT 1
       FROM public.client_ad_accounts ca
       WHERE ca.ad_account_id = _ad_account_id
         AND public.client_in_scope(ca.client_id, ca.brand_id)
     )
$$;

-- ============================================================== POLICIES
CREATE POLICY "ad_accounts read in scope" ON public.ad_accounts
  FOR SELECT TO authenticated
  USING (public.can_read_ad_account(id, brand_id, auth.uid()));
CREATE POLICY "ad_accounts authority write" ON public.ad_accounts
  FOR ALL TO authenticated
  USING (public.is_brand_integration_authority(brand_id, auth.uid()))
  WITH CHECK (public.is_brand_integration_authority(brand_id, auth.uid()));
CREATE POLICY "ad_accounts super admin" ON public.ad_accounts
  FOR ALL TO authenticated
  USING (public.is_super_admin(auth.uid()))
  WITH CHECK (public.is_super_admin(auth.uid()));

CREATE POLICY "client_ad_accounts read in scope" ON public.client_ad_accounts
  FOR SELECT TO authenticated
  USING (public.client_in_scope(client_id, brand_id));
CREATE POLICY "client_ad_accounts authority write" ON public.client_ad_accounts
  FOR ALL TO authenticated
  USING (public.is_brand_integration_authority(brand_id, auth.uid()) AND public.client_in_scope(client_id, brand_id))
  WITH CHECK (public.is_brand_integration_authority(brand_id, auth.uid()) AND public.client_in_scope(client_id, brand_id));
CREATE POLICY "client_ad_accounts super admin" ON public.client_ad_accounts
  FOR ALL TO authenticated
  USING (public.is_super_admin(auth.uid()))
  WITH CHECK (public.is_super_admin(auth.uid()));

CREATE POLICY "ad_entities read in scope" ON public.ad_entities
  FOR SELECT TO authenticated
  USING (public.can_read_ad_account(ad_account_id, brand_id, auth.uid()));
CREATE POLICY "ad_entities authority write" ON public.ad_entities
  FOR ALL TO authenticated
  USING (public.is_brand_integration_authority(brand_id, auth.uid()))
  WITH CHECK (public.is_brand_integration_authority(brand_id, auth.uid()));
CREATE POLICY "ad_entities super admin" ON public.ad_entities
  FOR ALL TO authenticated
  USING (public.is_super_admin(auth.uid()))
  WITH CHECK (public.is_super_admin(auth.uid()));

CREATE POLICY "ad_creatives read in scope" ON public.ad_creatives
  FOR SELECT TO authenticated
  USING (public.can_read_ad_account(ad_account_id, brand_id, auth.uid()));
CREATE POLICY "ad_creatives authority write" ON public.ad_creatives
  FOR ALL TO authenticated
  USING (public.is_brand_integration_authority(brand_id, auth.uid()))
  WITH CHECK (public.is_brand_integration_authority(brand_id, auth.uid()));
CREATE POLICY "ad_creatives super admin" ON public.ad_creatives
  FOR ALL TO authenticated
  USING (public.is_super_admin(auth.uid()))
  WITH CHECK (public.is_super_admin(auth.uid()));

CREATE POLICY "ad_insights read in scope" ON public.ad_insights_daily
  FOR SELECT TO authenticated
  USING (public.can_read_ad_account(ad_account_id, brand_id, auth.uid()));
CREATE POLICY "ad_insights authority write" ON public.ad_insights_daily
  FOR ALL TO authenticated
  USING (public.is_brand_integration_authority(brand_id, auth.uid()))
  WITH CHECK (public.is_brand_integration_authority(brand_id, auth.uid()));
CREATE POLICY "ad_insights super admin" ON public.ad_insights_daily
  FOR ALL TO authenticated
  USING (public.is_super_admin(auth.uid()))
  WITH CHECK (public.is_super_admin(auth.uid()));

-- ================================================================ TRIGGERS
CREATE OR REPLACE FUNCTION public.ads_touch_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE TRIGGER ad_accounts_touch BEFORE UPDATE ON public.ad_accounts
  FOR EACH ROW EXECUTE FUNCTION public.ads_touch_updated_at();
CREATE TRIGGER client_ad_accounts_touch BEFORE UPDATE ON public.client_ad_accounts
  FOR EACH ROW EXECUTE FUNCTION public.ads_touch_updated_at();
CREATE TRIGGER ad_entities_touch BEFORE UPDATE ON public.ad_entities
  FOR EACH ROW EXECUTE FUNCTION public.ads_touch_updated_at();
CREATE TRIGGER ad_creatives_touch BEFORE UPDATE ON public.ad_creatives
  FOR EACH ROW EXECUTE FUNCTION public.ads_touch_updated_at();
CREATE TRIGGER ad_insights_daily_touch BEFORE UPDATE ON public.ad_insights_daily
  FOR EACH ROW EXECUTE FUNCTION public.ads_touch_updated_at();

-- ---------------------------------------------------------------------------
-- 20260908181738_0813cc22-ce8b-4309-adc0-03c6cf5585e9.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.content_pipelines
  ADD COLUMN IF NOT EXISTS deleted_at timestamptz,
  ADD COLUMN IF NOT EXISTS deleted_by uuid;

ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS deleted_by uuid,
  ADD COLUMN IF NOT EXISTS deleted_reason text,
  ADD COLUMN IF NOT EXISTS deleted_pipeline_id uuid;

CREATE INDEX IF NOT EXISTS idx_posts_deleted_at
  ON public.posts (deleted_at) WHERE deleted_at IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_content_pipelines_deleted_at
  ON public.content_pipelines (deleted_at) WHERE deleted_at IS NOT NULL;

CREATE OR REPLACE FUNCTION public.purge_deleted_content()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cutoff timestamptz := now() - interval '30 days';
  v_post_ids uuid[];
  v_pipe_ids uuid[];
  v_posts int := 0;
  v_pipes int := 0;
BEGIN
  SELECT coalesce(array_agg(id), '{}') INTO v_post_ids
  FROM public.posts WHERE deleted_at IS NOT NULL AND deleted_at < v_cutoff;

  IF array_length(v_post_ids, 1) > 0 THEN
    DELETE FROM public.social_posts WHERE post_id = ANY(v_post_ids);
    DELETE FROM public.post_placements WHERE post_id = ANY(v_post_ids);
    DELETE FROM public.post_client_comments WHERE post_id = ANY(v_post_ids);
    DELETE FROM public.post_approvals WHERE post_id = ANY(v_post_ids);
    DELETE FROM public.card_approval_events WHERE post_id = ANY(v_post_ids);
    DELETE FROM public.card_approval_tokens WHERE post_id = ANY(v_post_ids);
    DELETE FROM public.work_comments WHERE post_id = ANY(v_post_ids);
    DELETE FROM public.work_links WHERE post_id = ANY(v_post_ids);
    DELETE FROM public.calendar_events WHERE post_id = ANY(v_post_ids);
    DELETE FROM public.posts WHERE id = ANY(v_post_ids);
    v_posts := array_length(v_post_ids, 1);
  END IF;

  SELECT coalesce(array_agg(id), '{}') INTO v_pipe_ids
  FROM public.content_pipelines WHERE deleted_at IS NOT NULL AND deleted_at < v_cutoff;

  IF array_length(v_pipe_ids, 1) > 0 THEN
    -- pipelines só saem de vez quando nenhuma peça (ativa ou na lixeira) depende deles
    SELECT coalesce(array_agg(p.id), '{}') INTO v_pipe_ids
    FROM public.content_pipelines p
    WHERE p.id = ANY(v_pipe_ids)
      AND NOT EXISTS (SELECT 1 FROM public.posts po WHERE po.pipeline_id = p.id);

    IF array_length(v_pipe_ids, 1) > 0 THEN
      DELETE FROM public.content_pipeline_stages WHERE pipeline_id = ANY(v_pipe_ids);
      DELETE FROM public.content_pipelines WHERE id = ANY(v_pipe_ids);
      v_pipes := array_length(v_pipe_ids, 1);
    END IF;
  END IF;

  RETURN jsonb_build_object('posts_purged', v_posts, 'pipelines_purged', v_pipes, 'cutoff', v_cutoff);
END;
$$;

REVOKE ALL ON FUNCTION public.purge_deleted_content() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.purge_deleted_content() TO service_role;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'purge-deleted-content-30d') THEN
      PERFORM cron.unschedule('purge-deleted-content-30d');
    END IF;
    PERFORM cron.schedule('purge-deleted-content-30d', '40 4 * * *', 'SELECT public.purge_deleted_content();');
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- 20260908183506_bb896577-81d3-4d45-b00b-958db59f4482.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.guard_content_trash_changes()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_brand_id uuid := coalesce(NEW.brand_id, OLD.brand_id);
  v_role text;
BEGIN
  IF OLD.deleted_at IS NOT DISTINCT FROM NEW.deleted_at
     AND OLD.deleted_by IS NOT DISTINCT FROM NEW.deleted_by THEN
    RETURN NEW;
  END IF;

  v_role := public.app_access_role(auth.uid(), v_brand_id);
  IF v_role NOT IN ('super_admin', 'admin') THEN
    RAISE EXCEPTION 'content_trash_admin_required';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS guard_posts_trash_changes ON public.posts;
CREATE TRIGGER guard_posts_trash_changes
BEFORE UPDATE OF deleted_at, deleted_by ON public.posts
FOR EACH ROW EXECUTE FUNCTION public.guard_content_trash_changes();

DROP TRIGGER IF EXISTS guard_content_pipelines_trash_changes ON public.content_pipelines;
CREATE TRIGGER guard_content_pipelines_trash_changes
BEFORE UPDATE OF deleted_at, deleted_by ON public.content_pipelines
FOR EACH ROW EXECUTE FUNCTION public.guard_content_trash_changes();

CREATE OR REPLACE FUNCTION public.purge_deleted_content()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_cutoff timestamptz := now() - interval '30 days';
  v_posts integer := 0;
  v_pipelines integer := 0;
BEGIN
  WITH removed AS (
    DELETE FROM public.posts
    WHERE deleted_at IS NOT NULL AND deleted_at < v_cutoff
    RETURNING id
  )
  SELECT count(*)::integer INTO v_posts FROM removed;

  WITH removed AS (
    DELETE FROM public.content_pipelines p
    WHERE p.deleted_at IS NOT NULL
      AND p.deleted_at < v_cutoff
      AND NOT EXISTS (SELECT 1 FROM public.posts po WHERE po.pipeline_id = p.id)
    RETURNING id
  )
  SELECT count(*)::integer INTO v_pipelines FROM removed;

  RETURN jsonb_build_object(
    'posts_purged', v_posts,
    'pipelines_purged', v_pipelines,
    'cutoff', v_cutoff
  );
END;
$$;

REVOKE ALL ON FUNCTION public.guard_content_trash_changes() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.guard_content_trash_changes() TO service_role;
REVOKE ALL ON FUNCTION public.purge_deleted_content() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.purge_deleted_content() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260908194421_f18bcda6-dc05-492f-a541-8c2a954bb995.sql
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.critical_action_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id uuid,
  actor_email text,
  action_key text NOT NULL,
  target_type text NOT NULL,
  target_id text,
  target_label text,
  brand_id uuid REFERENCES public.brands(id) ON DELETE SET NULL,
  impact jsonb NOT NULL DEFAULT '{}'::jsonb,
  result text NOT NULL DEFAULT 'success',
  error_message text,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS critical_action_events_created_idx
  ON public.critical_action_events (created_at DESC);
CREATE INDEX IF NOT EXISTS critical_action_events_actor_idx
  ON public.critical_action_events (actor_id, created_at DESC);
CREATE INDEX IF NOT EXISTS critical_action_events_action_idx
  ON public.critical_action_events (action_key, created_at DESC);

GRANT SELECT ON public.critical_action_events TO authenticated;
GRANT ALL ON public.critical_action_events TO service_role;

ALTER TABLE public.critical_action_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "critical events readable by super admin" ON public.critical_action_events;
CREATE POLICY "critical events readable by super admin"
  ON public.critical_action_events
  FOR SELECT
  TO authenticated
  USING (public.is_super_admin(auth.uid()));

-- ---------------------------------------------------------------------------
-- 20260909022303_37a45919-07c4-4fb2-b722-5aaa0fbe517a.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role text;
  v_full_name text;
  v_brand uuid;
  v_is_first boolean;
  v_ws_name text;
  v_ws_slug text;
  v_is_test boolean;
BEGIN
  v_role := lower(coalesce(NEW.raw_user_meta_data->>'role', ''));
  IF v_role NOT IN ('admin', 'manager', 'user', 'super_admin', 'portal_client') THEN
    v_role := 'user';
  END IF;

  v_is_test := coalesce(NEW.email, '') ~* '@(unitos-tests\.dev|unitos-qa\.test)$';

  SELECT NOT EXISTS (SELECT 1 FROM public.user_profiles) INTO v_is_first;
  IF v_is_first AND v_role <> 'portal_client' AND NOT v_is_test THEN
    v_role := 'super_admin';
  END IF;

  v_full_name := coalesce(
    NULLIF(trim(coalesce(NEW.raw_user_meta_data->>'full_name', '')), ''),
    NULLIF(trim(split_part(coalesce(NEW.email, ''), '@', 1)), ''),
    'Usuário'
  );

  INSERT INTO public.user_profiles (id, full_name, email, role)
  VALUES (
    NEW.id,
    v_full_name,
    NEW.email,
    CASE WHEN v_role = 'portal_client' THEN 'user' ELSE v_role END
  )
  ON CONFLICT (id) DO UPDATE
  SET email = EXCLUDED.email;

  IF v_role <> 'portal_client' AND NOT v_is_test THEN
    BEGIN
      SELECT id INTO v_brand FROM public.brands ORDER BY created_at LIMIT 1;

      IF v_brand IS NULL AND v_is_first THEN
        v_ws_name := coalesce(
          NULLIF(trim(NEW.raw_user_meta_data->>'workspace_name'), ''),
          'Workspace'
        );
        v_ws_slug := regexp_replace(lower(v_ws_name), '[^a-z0-9]+', '-', 'g');
        v_ws_slug := NULLIF(trim(both '-' from v_ws_slug), '');
        v_ws_slug := coalesce(v_ws_slug, 'workspace') || '-' || substr(NEW.id::text, 1, 8);

        INSERT INTO public.brands (name, slug, created_by)
        VALUES (left(v_ws_name, 80), v_ws_slug, NEW.id)
        RETURNING id INTO v_brand;
      END IF;

      IF v_brand IS NOT NULL THEN
        INSERT INTO public.brand_members (brand_id, user_id, role)
        VALUES (v_brand, NEW.id, CASE WHEN v_role = 'super_admin' THEN 'admin' ELSE v_role END::app_role)
        ON CONFLICT (brand_id, user_id) DO NOTHING;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE WARNING 'handle_new_user: falha ao vincular workspace para %: %', NEW.id, SQLERRM;
    END;
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.handle_new_user() TO service_role;

INSERT INTO public.user_profiles (id, full_name, email, role, requires_password_change)
SELECT
  u.id,
  coalesce(
    NULLIF(trim(coalesce(u.raw_user_meta_data->>'full_name', '')), ''),
    NULLIF(trim(split_part(coalesce(u.email, ''), '@', 1)), ''),
    'Usuário'
  ),
  u.email,
  'user',
  false
FROM auth.users u
LEFT JOIN public.user_profiles p ON p.id = u.id
WHERE p.id IS NULL
ON CONFLICT (id) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 20260909115900_9e6e667b-5437-4925-b2cc-2249f8073239.sql
-- ---------------------------------------------------------------------------
-- lovable-cron-fallback-reviewed: 1440 runs/day; fila de legendas de conteúdo: worker HTTP externo (agente de IA) que precisa concluir a legenda em ~1min após a aprovação da pauta, mesmo padrão do briefing-import-worker já existente
ALTER TABLE public.posts ADD COLUMN IF NOT EXISTS ai_phase_error text;

COMMENT ON COLUMN public.posts.ai_phase_error IS
  'Motivo da última falha de geração de legenda (classificação curta em pt-BR). NULL quando concluída.';

UPDATE public.posts
   SET ai_phase = 'copy_failed_retryable'
 WHERE ai_phase = 'copy_running'
   AND deleted_at IS NULL
   AND coalesce(copy, '') = ''
   AND (ai_phase_at IS NULL OR ai_phase_at < now() - interval '10 minutes');

DO $$
DECLARE
  v_url text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    RAISE NOTICE 'pg_cron ausente: agendamento post-content-resume nao criado';
    RETURN;
  END IF;

  SELECT regexp_replace(command, '.*url := ''([^'']+)/api/public/.*', '\1')
    INTO v_url
    FROM cron.job
   WHERE command LIKE '%/api/public/%'
   ORDER BY jobname
   LIMIT 1;

  IF v_url IS NULL OR v_url = '' THEN
    RAISE NOTICE 'URL da instalacao nao encontrada: post-content-resume nao criado';
    RETURN;
  END IF;

  PERFORM cron.unschedule('post-content-resume')
    WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'post-content-resume');

  PERFORM cron.schedule(
    'post-content-resume',
    '* * * * *',
    format($fmt$select net.http_post(
        url := %L,
        headers := jsonb_build_object('Content-Type','application/json','x-cron-secret', public.cron_secret()),
        body := '{"limit":3}'::jsonb
      );$fmt$, v_url || '/api/public/hooks/resume-post-content')
  );
END $$;

-- ---------------------------------------------------------------------------
-- 20260909121646_e8de3737-9d61-4fcc-bc7b-a24cf9593553.sql
-- ---------------------------------------------------------------------------
INSERT INTO public.feature_catalog (key, name, description, category, icon, default_enabled, is_available, is_core, sort_order)
VALUES ('messages', 'Mensagens', 'Central de mensagens entre time, clientes e portal.', 'Gestão', 'MessagesSquare', true, true, false, 105)
ON CONFLICT (key) DO UPDATE
  SET name = EXCLUDED.name,
      description = EXCLUDED.description,
      category = EXCLUDED.category,
      icon = EXCLUDED.icon,
      default_enabled = true,
      is_available = true,
      sort_order = EXCLUDED.sort_order,
      updated_at = now();

INSERT INTO public.brand_features (brand_id, feature_key, enabled)
SELECT b.id, 'messages', true FROM public.brands b
ON CONFLICT (brand_id, feature_key) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 20260909123027_58784256-1ee8-4436-b799-f1b9ee10eea5.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.access_profiles_system_defaults()
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  SELECT '[
    {"key":"atendimento","name":"Atendimento","permissions":{"clients":"full","briefing":"full","projects":"full","tasks":"full","planning":"full","content":"full","calendar":"view","approvals":"full","media_plans":"view","connections":"none","reports":"view","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","messages":"full","portal":"view"}},
    {"key":"criativo","name":"Criativo","permissions":{"clients":"view","briefing":"view","projects":"view","tasks":"own","planning":"own","content":"full","calendar":"view","approvals":"own","media_plans":"none","connections":"none","reports":"none","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","messages":"full","portal":"none"}},
    {"key":"trafego","name":"Tráfego","permissions":{"clients":"view","briefing":"view","projects":"view","tasks":"own","planning":"view","content":"own","calendar":"view","approvals":"view","media_plans":"full","connections":"view","reports":"full","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","messages":"full","portal":"none"}},
    {"key":"midia","name":"Mídia","permissions":{"clients":"view","briefing":"view","projects":"view","tasks":"own","planning":"view","content":"view","calendar":"view","approvals":"view","media_plans":"full","connections":"view","reports":"full","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","messages":"full","portal":"none"}},
    {"key":"producao","name":"Produção","permissions":{"clients":"view","briefing":"view","projects":"own","tasks":"full","planning":"view","content":"own","calendar":"full","approvals":"own","media_plans":"none","connections":"none","reports":"view","users":"none","settings":"none","ai":"own","brain":"view","chat":"full","messages":"full","portal":"none"}},
    {"key":"financeiro","name":"Financeiro","permissions":{"clients":"view","briefing":"none","projects":"view","tasks":"view","planning":"view","content":"none","calendar":"view","approvals":"none","media_plans":"view","connections":"none","reports":"full","users":"none","settings":"none","ai":"none","brain":"none","chat":"view","messages":"full","portal":"none"}},
    {"key":"total","name":"Total","permissions":{"clients":"full","briefing":"full","projects":"full","tasks":"full","planning":"full","content":"full","calendar":"full","approvals":"full","media_plans":"full","connections":"full","reports":"full","users":"full","settings":"full","ai":"full","brain":"full","chat":"full","messages":"full","portal":"full"}}
  ]'::jsonb;
$function$;

-- Perfis já existentes herdam o nível de Mensagens do Chat (padrão "full" quando ausente).
UPDATE public.access_profiles
   SET permissions = permissions || jsonb_build_object('messages', COALESCE(permissions ->> 'chat', 'full'))
 WHERE NOT (permissions ? 'messages');

-- Overrides individuais também herdam do Chat quando existirem.
UPDATE public.brand_members
   SET module_permissions = module_permissions || jsonb_build_object('messages', module_permissions ->> 'chat')
 WHERE module_permissions ? 'chat' AND NOT (module_permissions ? 'messages');

-- ---------------------------------------------------------------------------
-- 20260909124631_1afbb214-5574-4d0f-8098-b921291d4b36.sql
-- ---------------------------------------------------------------------------
-- lovable-cron-fallback-reviewed: 288 runs/day; wake-on-enqueue trigger is the primary path; this drain job is created only while pending copy rows exist and unschedules itself after drain, so idle days run 0 times
CREATE TABLE IF NOT EXISTS public.post_copy_queue_state (
  id boolean PRIMARY KEY DEFAULT true CHECK (id),
  last_notified_at timestamptz,
  drain_scheduled boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

GRANT ALL ON public.post_copy_queue_state TO service_role;
GRANT SELECT ON public.post_copy_queue_state TO authenticated;

ALTER TABLE public.post_copy_queue_state ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Super admin vê o estado da fila de legendas" ON public.post_copy_queue_state;
CREATE POLICY "Super admin vê o estado da fila de legendas"
  ON public.post_copy_queue_state FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()));

INSERT INTO public.post_copy_queue_state (id) VALUES (true) ON CONFLICT (id) DO NOTHING;

DROP TRIGGER IF EXISTS trg_post_copy_queue_state_updated_at ON public.post_copy_queue_state;
CREATE TRIGGER trg_post_copy_queue_state_updated_at
  BEFORE UPDATE ON public.post_copy_queue_state
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE OR REPLACE FUNCTION public.post_copy_queue_drain_on()
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_url text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
    RETURN false;
  END IF;
  IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'post-content-drain') THEN
    UPDATE public.post_copy_queue_state SET drain_scheduled = true WHERE id;
    RETURN true;
  END IF;

  SELECT rtrim(app_url, '/') INTO v_url FROM public.installation LIMIT 1;
  IF v_url IS NULL OR public.cron_secret() IS NULL THEN
    RETURN false;
  END IF;

  PERFORM cron.schedule(
    'post-content-drain',
    '*/5 * * * *',
    format($fmt$select net.http_post(
        url := %L,
        headers := jsonb_build_object('Content-Type','application/json','x-cron-secret', public.cron_secret()),
        body := '{}'::jsonb
      );$fmt$, v_url || '/api/public/hooks/resume-post-content')
  );
  UPDATE public.post_copy_queue_state SET drain_scheduled = true WHERE id;
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.post_copy_queue_drain_off()
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron')
     AND EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'post-content-drain') THEN
    PERFORM cron.unschedule('post-content-drain');
  END IF;
  UPDATE public.post_copy_queue_state SET drain_scheduled = false WHERE id;
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.post_copy_queue_notify()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_url text;
  v_fresh boolean;
BEGIN
  IF NEW.deleted_at IS NOT NULL THEN RETURN NEW; END IF;
  IF coalesce(NEW.copy, '') <> '' THEN RETURN NEW; END IF;
  IF coalesce(NEW.ai_phase, 'idea') NOT IN ('idea', 'copy_failed', 'copy_failed_retryable') THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'UPDATE'
     AND coalesce(OLD.ai_phase, 'idea') = coalesce(NEW.ai_phase, 'idea')
     AND coalesce(OLD.copy, '') = coalesce(NEW.copy, '') THEN
    RETURN NEW;
  END IF;

  UPDATE public.post_copy_queue_state
     SET last_notified_at = now()
   WHERE id
     AND (last_notified_at IS NULL OR last_notified_at < now() - interval '20 seconds')
  RETURNING true INTO v_fresh;

  PERFORM public.post_copy_queue_drain_on();

  IF NOT coalesce(v_fresh, false) THEN RETURN NEW; END IF;

  SELECT rtrim(app_url, '/') INTO v_url FROM public.installation LIMIT 1;
  IF v_url IS NULL OR public.cron_secret() IS NULL THEN RETURN NEW; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_net') THEN RETURN NEW; END IF;

  PERFORM net.http_post(
    url := v_url || '/api/public/hooks/resume-post-content',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', public.cron_secret()
    ),
    body := '{}'::jsonb
  );
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_post_copy_queue_notify ON public.posts;
CREATE TRIGGER trg_post_copy_queue_notify
  AFTER INSERT OR UPDATE OF ai_phase, copy ON public.posts
  FOR EACH ROW EXECUTE FUNCTION public.post_copy_queue_notify();

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron')
     AND EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'post-content-resume') THEN
    PERFORM cron.unschedule('post-content-resume');
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- 20260909124826_9469c003-0d2a-4c69-b261-b6fcdf2defd8.sql
-- ---------------------------------------------------------------------------
REVOKE EXECUTE ON FUNCTION public.post_copy_queue_drain_on() FROM anon, authenticated, public;
REVOKE EXECUTE ON FUNCTION public.post_copy_queue_drain_off() FROM anon, authenticated, public;
REVOKE EXECUTE ON FUNCTION public.post_copy_queue_notify() FROM anon, authenticated, public;
GRANT EXECUTE ON FUNCTION public.post_copy_queue_drain_on() TO service_role;
GRANT EXECUTE ON FUNCTION public.post_copy_queue_drain_off() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260909125050_71db4d5d-4841-4a86-b7fb-4316d201a1d4.sql
-- ---------------------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
     WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'posts'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.posts;
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- 20260909142218_c1bb2c1a-1a99-45fc-8e9a-99e38a5cca87.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.brand_briefing_versions ADD COLUMN IF NOT EXISTS label text;

-- ---------------------------------------------------------------------------
-- 20260909162128_f8fdb23a-d8d7-4a0a-b945-7c854ccaff1a.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.installation
  ADD COLUMN IF NOT EXISTS service_state text NOT NULL DEFAULT 'active',
  ADD COLUMN IF NOT EXISTS service_message text,
  ADD COLUMN IF NOT EXISTS service_until timestamptz,
  ADD COLUMN IF NOT EXISTS service_changed_at timestamptz,
  ADD COLUMN IF NOT EXISTS service_changed_by text;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'installation_service_state_check'
      AND conrelid = 'public.installation'::regclass
  ) THEN
    ALTER TABLE public.installation
      ADD CONSTRAINT installation_service_state_check
      CHECK (service_state IN ('active', 'maintenance', 'suspended'));
  END IF;
END $$;

COMMENT ON COLUMN public.installation.service_state IS 'active | maintenance (atualizacao em andamento) | suspended (acesso bloqueado)';

-- ---------------------------------------------------------------------------
-- 20260910231300_815eb189-0138-48d8-acd2-c0ec799d5963.sql
-- ---------------------------------------------------------------------------
-- 1) Participantes: permitir que o criador da conversa insira os primeiros participantes.
DROP POLICY IF EXISTS "thread participants managed by team" ON public.message_thread_participants;
CREATE POLICY "thread participants managed by team"
  ON public.message_thread_participants
  FOR INSERT
  TO authenticated
  WITH CHECK (
    (
      public.can_access_message_thread(thread_id, auth.uid())
      AND EXISTS (
        SELECT 1 FROM public.message_threads t
         WHERE t.id = message_thread_participants.thread_id
           AND public.is_brand_member(t.brand_id, auth.uid())
      )
    )
    OR EXISTS (
      SELECT 1 FROM public.message_threads t
       WHERE t.id = message_thread_participants.thread_id
         AND t.created_by = auth.uid()
         AND public.is_brand_member(t.brand_id, auth.uid())
    )
  );

-- 2) Criação atômica e validada da conversa (+ participantes).
CREATE OR REPLACE FUNCTION public.create_message_thread(
  _brand_id uuid,
  _scope text,
  _subject text,
  _client_id uuid DEFAULT NULL,
  _project_id uuid DEFAULT NULL,
  _visibility text DEFAULT 'internal',
  _participant_ids uuid[] DEFAULT '{}'::uuid[]
)
RETURNS uuid
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_user uuid := auth.uid();
  v_scope text := _scope;
  v_visibility text;
  v_subject text := btrim(coalesce(_subject, ''));
  v_client uuid;
  v_project uuid;
  v_thread uuid;
  v_ids uuid[];
BEGIN
  IF v_user IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  IF v_scope NOT IN ('client', 'team_dm', 'project') THEN
    RAISE EXCEPTION 'Escopo de conversa inválido';
  END IF;

  IF length(v_subject) < 2 THEN
    RAISE EXCEPTION 'Assunto obrigatório';
  END IF;

  IF NOT public.is_brand_member(_brand_id, v_user) THEN
    RAISE EXCEPTION 'Forbidden: workspace fora do seu escopo';
  END IF;

  IF NOT public.has_module_access(v_user, _brand_id, 'messages', 'own') THEN
    RAISE EXCEPTION 'Forbidden: sem permissão suficiente no módulo messages';
  END IF;

  -- Vínculos por escopo (mesmas fontes canônicas de autorização).
  v_client := CASE WHEN v_scope = 'team_dm' THEN NULL ELSE _client_id END;
  v_project := CASE WHEN v_scope = 'project' THEN _project_id ELSE NULL END;
  v_visibility := CASE WHEN v_scope = 'client' THEN coalesce(_visibility, 'internal') ELSE 'internal' END;

  IF v_visibility NOT IN ('internal', 'shared_with_client') THEN
    RAISE EXCEPTION 'Visibilidade inválida';
  END IF;

  IF v_scope <> 'team_dm' THEN
    IF v_client IS NULL THEN
      RAISE EXCEPTION 'Selecione o cliente da conversa';
    END IF;
    IF NOT public.can_access_client(v_client, v_user) THEN
      RAISE EXCEPTION 'Forbidden: cliente fora do seu escopo';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.clients c WHERE c.id = v_client AND c.brand_id = _brand_id) THEN
      RAISE EXCEPTION 'Cliente não pertence a este workspace';
    END IF;
  END IF;

  IF v_scope = 'project' THEN
    IF v_project IS NULL THEN
      RAISE EXCEPTION 'Selecione o projeto da conversa';
    END IF;
    IF NOT public.can_access_project(v_project, v_user) THEN
      RAISE EXCEPTION 'Forbidden: projeto fora do seu escopo';
    END IF;
  END IF;

  INSERT INTO public.message_threads (
    brand_id, scope, subject, visibility, client_id, project_id, created_by
  ) VALUES (
    _brand_id, v_scope, v_subject, v_visibility, v_client, v_project, v_user
  )
  RETURNING id INTO v_thread;

  -- Participantes: autor + selecionados válidos.
  SELECT array_agg(DISTINCT x) INTO v_ids
    FROM unnest(array_append(coalesce(_participant_ids, '{}'::uuid[]), v_user)) AS x
   WHERE x IS NOT NULL;

  -- Equipe do workspace.
  INSERT INTO public.message_thread_participants (thread_id, user_id, role_in_thread)
  SELECT v_thread, bm.user_id, 'team'
    FROM public.brand_members bm
   WHERE bm.brand_id = _brand_id
     AND bm.is_active
     AND bm.role <> 'client'
     AND bm.user_id = ANY (v_ids)
  ON CONFLICT (thread_id, user_id) DO NOTHING;

  -- Super Admin sem membership explícita (autor) também entra.
  IF NOT EXISTS (
    SELECT 1 FROM public.message_thread_participants p
     WHERE p.thread_id = v_thread AND p.user_id = v_user
  ) AND public.is_super_admin(v_user) THEN
    INSERT INTO public.message_thread_participants (thread_id, user_id, role_in_thread)
    VALUES (v_thread, v_user, 'team')
    ON CONFLICT (thread_id, user_id) DO NOTHING;
  END IF;

  -- Contatos do portal apenas em conversa de cliente compartilhada.
  IF v_scope = 'client' AND v_visibility = 'shared_with_client' AND v_client IS NOT NULL THEN
    INSERT INTO public.message_thread_participants (thread_id, user_id, role_in_thread)
    SELECT v_thread, cm.user_id, 'portal_client'
      FROM public.client_members cm
     WHERE cm.client_id = v_client
       AND cm.role = 'portal_client'
       AND cm.user_id = ANY (v_ids)
    ON CONFLICT (thread_id, user_id) DO NOTHING;
  END IF;

  RETURN v_thread;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_message_thread(uuid, text, text, uuid, uuid, text, uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.create_message_thread(uuid, text, text, uuid, uuid, text, uuid[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_message_thread(uuid, text, text, uuid, uuid, text, uuid[]) TO service_role;

-- ---------------------------------------------------------------------------
-- 20260911193252_ddd0c9a3-b89f-4294-972d-ff60f7d32dcb.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.protect_pipeline_delete()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_next uuid;
BEGIN
  -- Durante ON DELETE CASCADE, a linha-pai de clients já não está visível.
  -- Nesse caso, todos os pipelines do cliente devem acompanhar a exclusão.
  IF NOT EXISTS (
    SELECT 1
    FROM public.clients c
    WHERE c.id = OLD.client_id
  ) THEN
    RETURN OLD;
  END IF;

  -- Em uma exclusão isolada, o cliente ainda existe: preserve sempre um
  -- pipeline padrão e bloqueie a remoção do último pipeline.
  IF OLD.is_default THEN
    SELECT id INTO v_next
      FROM public.content_pipelines
      WHERE client_id = OLD.client_id
        AND id <> OLD.id
      ORDER BY position ASC, created_at ASC
      LIMIT 1;

    IF v_next IS NULL THEN
      RAISE EXCEPTION 'cannot_delete_last_pipeline';
    END IF;

    UPDATE public.content_pipelines
       SET is_default = true
     WHERE id = v_next;
  END IF;

  RETURN OLD;
END;
$$;

-- ---------------------------------------------------------------------------
-- 20260911193403_611ca9cf-10be-4d89-b306-6aa23c643b6c.sql
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.protect_pipeline_delete() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.protect_pipeline_delete() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260912153717_9f08f144-5f0f-45bf-9a6c-61751f2eab90.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.effective_module_permissions(_user_id uuid, _brand_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_role text;
  v_profile jsonb := '{}'::jsonb;
  v_override jsonb := '{}'::jsonb;
  v_total jsonb;
BEGIN
  IF _user_id IS NULL OR _brand_id IS NULL THEN
    RETURN '{}'::jsonb;
  END IF;

  IF auth.role() <> 'service_role' AND auth.uid() IS DISTINCT FROM _user_id THEN
    RETURN '{}'::jsonb;
  END IF;

  SELECT (public.access_profiles_system_defaults() -> 6) -> 'permissions' INTO v_total;

  IF public.is_super_admin(_user_id) THEN
    RETURN v_total;
  END IF;

  SELECT lower(bm.role::text),
         COALESCE(ap.permissions, '{}'::jsonb),
         COALESCE(bm.module_permissions, '{}'::jsonb)
    INTO v_role, v_profile, v_override
    FROM public.brand_members bm
    LEFT JOIN public.access_profiles ap ON ap.id = bm.access_profile_id
   WHERE bm.brand_id = _brand_id AND bm.user_id = _user_id;

  IF v_role IS NULL THEN
    RETURN '{}'::jsonb;
  END IF;

  IF v_role IN ('owner','admin','manager') THEN
    RETURN v_total;
  END IF;

  RETURN v_profile || v_override;
END;
$function$;

REVOKE ALL ON FUNCTION public.effective_module_permissions(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.effective_module_permissions(uuid, uuid) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 20260912164848_cc1085af-c3c4-4698-9120-900c1fb66f95.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.whatsapp_recipients
  ADD COLUMN IF NOT EXISTS is_default boolean NOT NULL DEFAULT false;

CREATE UNIQUE INDEX IF NOT EXISTS whatsapp_recipients_one_default_per_client
  ON public.whatsapp_recipients (brand_id, client_id)
  WHERE client_id IS NOT NULL AND is_default = true AND is_active = true;

CREATE TABLE public.client_automation_dates (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  name text NOT NULL,
  date_value date NOT NULL,
  send_time time NOT NULL DEFAULT '09:00',
  repeats_annually boolean NOT NULL DEFAULT true,
  is_active boolean NOT NULL DEFAULT true,
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.client_automation_dates TO authenticated;
GRANT ALL ON public.client_automation_dates TO service_role;
ALTER TABLE public.client_automation_dates ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.client_automation_rules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  recipient_id uuid NOT NULL REFERENCES public.whatsapp_recipients(id) ON DELETE RESTRICT,
  instance_id uuid NOT NULL REFERENCES public.evolution_instances(id) ON DELETE RESTRICT,
  custom_date_id uuid REFERENCES public.client_automation_dates(id) ON DELETE CASCADE,
  name text NOT NULL,
  trigger_type text NOT NULL,
  event_key text,
  schedule_config jsonb NOT NULL DEFAULT '{}'::jsonb,
  message_template text NOT NULL,
  timezone text NOT NULL DEFAULT 'America/Sao_Paulo',
  is_active boolean NOT NULL DEFAULT false,
  next_run_at timestamptz,
  last_run_at timestamptz,
  created_by uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT client_automation_rules_trigger_type CHECK (trigger_type IN ('fixed','recurring','system_event','client_date')),
  CONSTRAINT client_automation_rules_event_shape CHECK (
    (trigger_type = 'system_event' AND event_key IS NOT NULL)
    OR (trigger_type = 'client_date' AND custom_date_id IS NOT NULL)
    OR (trigger_type IN ('fixed','recurring') AND event_key IS NULL AND custom_date_id IS NULL)
  )
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.client_automation_rules TO authenticated;
GRANT ALL ON public.client_automation_rules TO service_role;
ALTER TABLE public.client_automation_rules ENABLE ROW LEVEL SECURITY;

CREATE INDEX client_automation_rules_due_idx
  ON public.client_automation_rules (next_run_at)
  WHERE is_active = true AND next_run_at IS NOT NULL;
CREATE INDEX client_automation_rules_event_idx
  ON public.client_automation_rules (brand_id, client_id, event_key)
  WHERE is_active = true AND trigger_type = 'system_event';

CREATE TABLE public.client_automation_dispatches (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  rule_id uuid NOT NULL REFERENCES public.client_automation_rules(id) ON DELETE CASCADE,
  recipient_id uuid NOT NULL REFERENCES public.whatsapp_recipients(id) ON DELETE RESTRICT,
  instance_id uuid NOT NULL REFERENCES public.evolution_instances(id) ON DELETE RESTRICT,
  occurrence_key text NOT NULL,
  scheduled_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'pending',
  attempts integer NOT NULL DEFAULT 0,
  max_attempts integer NOT NULL DEFAULT 4,
  retry_at timestamptz,
  locked_at timestamptz,
  lock_owner text,
  event_context jsonb NOT NULL DEFAULT '{}'::jsonb,
  rendered_message text,
  last_error text,
  sent_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT client_automation_dispatches_status CHECK (status IN ('pending','processing','retry','sent','failed','cancelled')),
  CONSTRAINT client_automation_dispatches_attempts CHECK (attempts >= 0 AND max_attempts BETWEEN 1 AND 10),
  CONSTRAINT client_automation_dispatches_occurrence_unique UNIQUE (rule_id, occurrence_key)
);
GRANT SELECT ON public.client_automation_dispatches TO authenticated;
GRANT ALL ON public.client_automation_dispatches TO service_role;
ALTER TABLE public.client_automation_dispatches ENABLE ROW LEVEL SECURITY;
CREATE INDEX client_automation_dispatches_due_idx
  ON public.client_automation_dispatches (coalesce(retry_at, scheduled_at), created_at)
  WHERE status IN ('pending','retry');

CREATE TABLE public.client_automation_attempts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  dispatch_id uuid NOT NULL REFERENCES public.client_automation_dispatches(id) ON DELETE CASCADE,
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  attempt_number integer NOT NULL,
  status text NOT NULL,
  masked_destination text,
  provider_message_id text,
  error_message text,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT client_automation_attempts_status CHECK (status IN ('sent','failed','skipped')),
  CONSTRAINT client_automation_attempts_unique UNIQUE (dispatch_id, attempt_number)
);
GRANT SELECT ON public.client_automation_attempts TO authenticated;
GRANT ALL ON public.client_automation_attempts TO service_role;
ALTER TABLE public.client_automation_attempts ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.can_manage_client_automations(_brand_id uuid, _client_id uuid, _user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.can_access_client(_client_id, _user_id)
    AND public.app_access_role(_user_id, _brand_id) = ANY (ARRAY['super_admin','admin']);
$$;
REVOKE ALL ON FUNCTION public.can_manage_client_automations(uuid,uuid,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_manage_client_automations(uuid,uuid,uuid) TO authenticated, service_role;

CREATE POLICY client_automation_dates_read ON public.client_automation_dates
  FOR SELECT TO authenticated USING (public.can_access_client(client_id, auth.uid()));
CREATE POLICY client_automation_dates_manage ON public.client_automation_dates
  FOR ALL TO authenticated
  USING (public.can_manage_client_automations(brand_id, client_id, auth.uid()))
  WITH CHECK (public.can_manage_client_automations(brand_id, client_id, auth.uid()));

CREATE POLICY client_automation_rules_read ON public.client_automation_rules
  FOR SELECT TO authenticated USING (public.can_access_client(client_id, auth.uid()));
CREATE POLICY client_automation_rules_manage ON public.client_automation_rules
  FOR ALL TO authenticated
  USING (public.can_manage_client_automations(brand_id, client_id, auth.uid()))
  WITH CHECK (public.can_manage_client_automations(brand_id, client_id, auth.uid()));

CREATE POLICY client_automation_dispatches_read ON public.client_automation_dispatches
  FOR SELECT TO authenticated USING (public.can_access_client(client_id, auth.uid()));
CREATE POLICY client_automation_attempts_read ON public.client_automation_attempts
  FOR SELECT TO authenticated USING (public.can_access_client(client_id, auth.uid()));

CREATE OR REPLACE FUNCTION public.validate_client_automation_scope()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.clients c WHERE c.id = NEW.client_id AND c.brand_id = NEW.brand_id) THEN
    RAISE EXCEPTION 'cliente fora do workspace';
  END IF;
  IF TG_TABLE_NAME = 'client_automation_rules' THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.whatsapp_recipients r
      WHERE r.id = NEW.recipient_id AND r.brand_id = NEW.brand_id AND r.client_id = NEW.client_id AND r.is_active
    ) THEN RAISE EXCEPTION 'destino inválido para o cliente'; END IF;
    IF NOT EXISTS (
      SELECT 1 FROM public.evolution_instances i
      WHERE i.id = NEW.instance_id AND i.brand_id = NEW.brand_id AND (i.client_id IS NULL OR i.client_id = NEW.client_id)
    ) THEN RAISE EXCEPTION 'instância inválida para o cliente'; END IF;
    IF NEW.custom_date_id IS NOT NULL AND NOT EXISTS (
      SELECT 1 FROM public.client_automation_dates d
      WHERE d.id = NEW.custom_date_id AND d.brand_id = NEW.brand_id AND d.client_id = NEW.client_id
    ) THEN RAISE EXCEPTION 'data personalizada inválida para o cliente'; END IF;
  END IF;
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.validate_client_automation_scope() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.validate_client_automation_scope() TO service_role;

CREATE TRIGGER client_automation_dates_validate
BEFORE INSERT OR UPDATE ON public.client_automation_dates
FOR EACH ROW EXECUTE FUNCTION public.validate_client_automation_scope();
CREATE TRIGGER client_automation_rules_validate
BEFORE INSERT OR UPDATE ON public.client_automation_rules
FOR EACH ROW EXECUTE FUNCTION public.validate_client_automation_scope();

CREATE OR REPLACE FUNCTION public.claim_client_automation_dispatches(_owner text, _limit integer DEFAULT 25, _lease_seconds integer DEFAULT 300)
RETURNS SETOF public.client_automation_dispatches
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF current_setting('request.jwt.claim.role', true) IS DISTINCT FROM 'service_role' THEN
    RAISE EXCEPTION 'forbidden';
  END IF;
  RETURN QUERY
  WITH due AS (
    SELECT d.id
    FROM public.client_automation_dispatches d
    WHERE (
      d.status IN ('pending','retry')
      AND coalesce(d.retry_at, d.scheduled_at) <= now()
    ) OR (
      d.status = 'processing'
      AND d.locked_at < now() - make_interval(secs => _lease_seconds)
    )
    ORDER BY coalesce(d.retry_at, d.scheduled_at), d.created_at
    FOR UPDATE SKIP LOCKED
    LIMIT least(greatest(_limit, 1), 100)
  )
  UPDATE public.client_automation_dispatches d
  SET status = 'processing', locked_at = now(), lock_owner = _owner,
      attempts = d.attempts + 1, updated_at = now()
  FROM due
  WHERE d.id = due.id
  RETURNING d.*;
END;
$$;
REVOKE ALL ON FUNCTION public.claim_client_automation_dispatches(text,integer,integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_client_automation_dispatches(text,integer,integer) TO service_role;

CREATE OR REPLACE FUNCTION public.enqueue_client_automation_event(
  _brand_id uuid, _client_id uuid, _event_key text, _entity_key text, _context jsonb DEFAULT '{}'::jsonb
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE v_count integer;
BEGIN
  INSERT INTO public.client_automation_dispatches (
    brand_id, client_id, rule_id, recipient_id, instance_id, occurrence_key,
    scheduled_at, event_context
  )
  SELECT r.brand_id, r.client_id, r.id, r.recipient_id, r.instance_id,
         _event_key || ':' || _entity_key, now(), coalesce(_context, '{}'::jsonb)
  FROM public.client_automation_rules r
  JOIN public.brand_features bf ON bf.brand_id = r.brand_id AND bf.feature_key = 'automations' AND bf.enabled
  WHERE r.brand_id = _brand_id AND r.client_id = _client_id
    AND r.trigger_type = 'system_event' AND r.event_key = _event_key AND r.is_active
  ON CONFLICT (rule_id, occurrence_key) DO NOTHING;
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;
REVOKE ALL ON FUNCTION public.enqueue_client_automation_event(uuid,uuid,text,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.enqueue_client_automation_event(uuid,uuid,text,text,jsonb) TO service_role;

-- ---------------------------------------------------------------------------
-- 20260912165512_f3813097-7f10-4eb4-8477-2b90bf0bd8cd.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.can_manage_client_automations(uuid, uuid, uuid) SECURITY INVOKER;

-- ---------------------------------------------------------------------------
-- 20260912171851_0d28d628-671f-470d-9b54-4d0147028153.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_client_default_whatsapp_recipient(
  _brand_id uuid, _client_id uuid, _recipient_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.can_manage_client_automations(_brand_id, _client_id, auth.uid()) THEN
    RAISE EXCEPTION 'forbidden';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.whatsapp_recipients
    WHERE id = _recipient_id AND brand_id = _brand_id AND client_id = _client_id AND is_active
  ) THEN
    RAISE EXCEPTION 'destino inválido para este cliente';
  END IF;
  UPDATE public.whatsapp_recipients
  SET is_default = (id = _recipient_id)
  WHERE brand_id = _brand_id AND client_id = _client_id;
END;
$$;
REVOKE ALL ON FUNCTION public.set_client_default_whatsapp_recipient(uuid,uuid,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_client_default_whatsapp_recipient(uuid,uuid,uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.emit_client_automation_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_event text;
  v_entity text;
  v_context jsonb;
BEGIN
  IF TG_TABLE_NAME = 'tasks' THEN
    IF TG_OP = 'INSERT' AND NEW.assignee_id IS NOT NULL THEN
      v_event := 'task.assigned';
    ELSIF TG_OP = 'UPDATE' AND NEW.assignee_id IS DISTINCT FROM OLD.assignee_id AND NEW.assignee_id IS NOT NULL THEN
      v_event := 'task.assigned';
    ELSIF TG_OP = 'UPDATE' AND NEW.due_at IS NOT NULL AND NEW.due_at <= now()
          AND (OLD.due_at IS NULL OR OLD.due_at > now()) THEN
      v_event := 'task.due';
    END IF;
    v_entity := NEW.id::text;
    v_context := jsonb_build_object('task', jsonb_build_object('id', NEW.id, 'title', NEW.title, 'due_at', NEW.due_at));
  ELSIF TG_TABLE_NAME = 'posts' THEN
    IF TG_OP = 'UPDATE' AND OLD.stage IS DISTINCT FROM NEW.stage AND NEW.stage = 'review'::public.post_stage THEN
      v_event := 'approval.requested';
    ELSIF TG_OP = 'UPDATE' AND OLD.stage IS DISTINCT FROM NEW.stage AND NEW.stage = 'approved'::public.post_stage THEN
      v_event := 'approval.approved';
    ELSIF TG_OP = 'UPDATE' AND OLD.review_status IS DISTINCT FROM NEW.review_status AND NEW.review_status = 'rework' THEN
      v_event := 'approval.rework';
    ELSIF TG_OP = 'UPDATE' AND OLD.schedule_status IS DISTINCT FROM NEW.schedule_status AND NEW.schedule_status = 'scheduled' THEN
      v_event := 'publication.scheduled';
    ELSIF TG_OP = 'UPDATE' AND OLD.published_at IS NULL AND NEW.published_at IS NOT NULL THEN
      v_event := 'publication.published';
    ELSIF TG_OP = 'UPDATE' AND OLD.schedule_status IS DISTINCT FROM NEW.schedule_status AND NEW.schedule_status = 'failed' THEN
      v_event := 'publication.failed';
    END IF;
    v_entity := NEW.id::text;
    v_context := jsonb_build_object('post', jsonb_build_object('id', NEW.id, 'title', NEW.title, 'scheduled_at', NEW.scheduled_at));
  ELSIF TG_TABLE_NAME = 'brand_briefing_requests' THEN
    IF TG_OP = 'INSERT' OR (TG_OP = 'UPDATE' AND OLD.status IS DISTINCT FROM NEW.status AND NEW.status = 'requested') THEN
      v_event := 'briefing.requested';
    END IF;
    v_entity := NEW.id::text;
    v_context := jsonb_build_object('briefing', jsonb_build_object('id', NEW.id, 'due_at', NEW.due_at));
  ELSIF TG_TABLE_NAME = 'client_portal_access' THEN
    IF TG_OP = 'INSERT' OR TG_OP = 'UPDATE' THEN
      v_event := 'portal.access';
    END IF;
    v_entity := NEW.client_id::text || ':' || extract(epoch FROM NEW.updated_at)::bigint::text;
    v_context := '{}'::jsonb;
  END IF;

  IF v_event IS NOT NULL AND NEW.brand_id IS NOT NULL AND NEW.client_id IS NOT NULL THEN
    PERFORM public.enqueue_client_automation_event(NEW.brand_id, NEW.client_id, v_event, v_entity, v_context);
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.emit_client_automation_event() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.emit_client_automation_event() TO service_role;

CREATE TRIGGER tasks_emit_client_automation
AFTER INSERT OR UPDATE OF assignee_id, due_at ON public.tasks
FOR EACH ROW EXECUTE FUNCTION public.emit_client_automation_event();
CREATE TRIGGER posts_emit_client_automation
AFTER UPDATE OF stage, review_status, schedule_status, published_at ON public.posts
FOR EACH ROW EXECUTE FUNCTION public.emit_client_automation_event();
CREATE TRIGGER briefing_requests_emit_client_automation
AFTER INSERT OR UPDATE OF status ON public.brand_briefing_requests
FOR EACH ROW EXECUTE FUNCTION public.emit_client_automation_event();
CREATE TRIGGER portal_access_emit_client_automation
AFTER INSERT OR UPDATE ON public.client_portal_access
FOR EACH ROW EXECUTE FUNCTION public.emit_client_automation_event();

-- ---------------------------------------------------------------------------
-- 20260912172003_b8625f53-2c90-4d2c-9886-e7cd3d473155.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.set_client_default_whatsapp_recipient(uuid,uuid,uuid) SECURITY INVOKER;

-- ---------------------------------------------------------------------------
-- 20260912172140_457339d7-dcf5-4f3c-8276-590c5e8adf74.sql
-- ---------------------------------------------------------------------------
INSERT INTO public.feature_catalog (key, name, description, category, icon, is_core, sort_order, is_available, default_enabled)
VALUES ('automations', 'Automações', 'Disparos programados e por eventos via WhatsApp para cada cliente.', 'Comunicação', 'Zap', false, 115, true, false)
ON CONFLICT (key) DO UPDATE SET name=EXCLUDED.name, description=EXCLUDED.description, category=EXCLUDED.category, icon=EXCLUDED.icon, is_core=false, sort_order=EXCLUDED.sort_order, is_available=true, default_enabled=false, updated_at=now();

CREATE OR REPLACE FUNCTION public.emit_client_automation_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_event text;
  v_entity text;
  v_context jsonb;
BEGIN
  IF TG_TABLE_NAME = 'tasks' THEN
    IF TG_OP = 'INSERT' AND NEW.assignee_id IS NOT NULL THEN
      v_event := 'task.assigned';
    ELSIF TG_OP = 'UPDATE' AND NEW.assignee_id IS DISTINCT FROM OLD.assignee_id AND NEW.assignee_id IS NOT NULL THEN
      v_event := 'task.assigned';
    END IF;
    v_entity := NEW.id::text;
    v_context := jsonb_build_object('task', jsonb_build_object('id', NEW.id, 'title', NEW.title, 'due_at', NEW.due_at));
  ELSIF TG_TABLE_NAME = 'posts' THEN
    IF OLD.stage IS DISTINCT FROM NEW.stage AND NEW.stage = 'review'::public.post_stage THEN
      v_event := 'approval.requested';
    ELSIF OLD.stage IS DISTINCT FROM NEW.stage AND NEW.stage = 'approved'::public.post_stage THEN
      v_event := 'approval.approved';
    ELSIF OLD.review_status IS DISTINCT FROM NEW.review_status AND NEW.review_status = 'rework' THEN
      v_event := 'approval.rework';
    ELSIF OLD.scheduled_at IS NULL AND NEW.scheduled_at IS NOT NULL THEN
      v_event := 'publication.scheduled';
    ELSIF OLD.published_at IS NULL AND NEW.published_at IS NOT NULL THEN
      v_event := 'publication.published';
    ELSIF OLD.schedule_status IS DISTINCT FROM NEW.schedule_status AND NEW.schedule_status = 'failed' THEN
      v_event := 'publication.failed';
    END IF;
    v_entity := NEW.id::text;
    v_context := jsonb_build_object('post', jsonb_build_object('id', NEW.id, 'title', NEW.title, 'scheduled_at', NEW.scheduled_at));
  ELSIF TG_TABLE_NAME = 'brand_briefing_requests' THEN
    IF TG_OP = 'INSERT' OR (TG_OP = 'UPDATE' AND OLD.status IS DISTINCT FROM NEW.status AND NEW.status = 'requested') THEN
      v_event := 'briefing.requested';
    END IF;
    v_entity := NEW.id::text;
    v_context := jsonb_build_object('briefing', jsonb_build_object('id', NEW.id, 'due_at', NEW.due_at));
  ELSIF TG_TABLE_NAME = 'client_portal_access' THEN
    IF TG_OP = 'INSERT' OR OLD.permissions IS DISTINCT FROM NEW.permissions OR OLD.owner_user_id IS DISTINCT FROM NEW.owner_user_id THEN
      v_event := 'portal.access';
    END IF;
    v_entity := NEW.client_id::text || ':' || md5(coalesce(NEW.permissions::text, '') || coalesce(NEW.owner_user_id::text, ''));
    v_context := '{}'::jsonb;
  END IF;

  IF v_event IS NOT NULL AND NEW.brand_id IS NOT NULL AND NEW.client_id IS NOT NULL THEN
    PERFORM public.enqueue_client_automation_event(NEW.brand_id, NEW.client_id, v_event, v_entity, v_context);
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.emit_client_automation_event() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.emit_client_automation_event() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260912172424_2b8fe489-73b5-42e4-878c-629d6ccd7656.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enqueue_client_automation_event(
  _brand_id uuid, _client_id uuid, _event_key text, _entity_key text, _context jsonb DEFAULT '{}'::jsonb
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE v_count integer;
BEGIN
  INSERT INTO public.client_automation_dispatches (
    brand_id, client_id, rule_id, recipient_id, instance_id, occurrence_key,
    scheduled_at, event_context
  )
  SELECT r.brand_id, r.client_id, r.id, r.recipient_id, r.instance_id,
         _event_key || ':' || _entity_key, now(), coalesce(_context, '{}'::jsonb)
  FROM public.client_automation_rules r
  JOIN public.brand_features bf ON bf.brand_id = r.brand_id AND bf.feature_key = 'automations' AND bf.enabled
  WHERE r.brand_id = _brand_id AND r.client_id = _client_id
    AND r.trigger_type = 'system_event' AND r.event_key = _event_key AND r.is_active
  ON CONFLICT (rule_id, occurrence_key) DO NOTHING;
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;
REVOKE ALL ON FUNCTION public.enqueue_client_automation_event(uuid,uuid,text,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.enqueue_client_automation_event(uuid,uuid,text,text,jsonb) TO service_role;

CREATE OR REPLACE FUNCTION public.set_client_default_whatsapp_recipient(
  _brand_id uuid, _client_id uuid, _recipient_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
BEGIN
  IF NOT public.can_manage_client_automations(_brand_id, _client_id, auth.uid()) THEN
    RAISE EXCEPTION 'forbidden';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.whatsapp_recipients
    WHERE id = _recipient_id AND brand_id = _brand_id AND client_id = _client_id AND is_active
  ) THEN
    RAISE EXCEPTION 'destino inválido para este cliente';
  END IF;
  UPDATE public.whatsapp_recipients SET is_default = false
  WHERE brand_id = _brand_id AND client_id = _client_id AND is_default;
  UPDATE public.whatsapp_recipients SET is_default = true
  WHERE id = _recipient_id AND brand_id = _brand_id AND client_id = _client_id;
END;
$$;
REVOKE ALL ON FUNCTION public.set_client_default_whatsapp_recipient(uuid,uuid,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_client_default_whatsapp_recipient(uuid,uuid,uuid) TO authenticated, service_role;

DROP TRIGGER IF EXISTS posts_emit_client_automation ON public.posts;
CREATE TRIGGER posts_emit_client_automation
AFTER UPDATE OF stage, review_status, schedule_status, scheduled_at, published_at ON public.posts
FOR EACH ROW EXECUTE FUNCTION public.emit_client_automation_event();

-- ---------------------------------------------------------------------------
-- 20260912180139_095644c2-c8cf-440d-a218-b144ed4f4a13.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.clean_mention_tokens(_body text)
RETURNS text
LANGUAGE sql
IMMUTABLE
PARALLEL SAFE
SET search_path = public
AS $$
  SELECT regexp_replace(
    coalesce(_body, ''),
    '@\[([^]\n]+)\]\([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\)',
    '@\1',
    'g'
  )
$$;

REVOKE ALL ON FUNCTION public.clean_mention_tokens(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.clean_mention_tokens(text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.sanitize_mention_body()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  NEW.body := public.clean_mention_tokens(NEW.body);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS messages_sanitize_mentions ON public.messages;
CREATE TRIGGER messages_sanitize_mentions
BEFORE INSERT OR UPDATE OF body ON public.messages
FOR EACH ROW EXECUTE FUNCTION public.sanitize_mention_body();

DROP TRIGGER IF EXISTS task_comments_sanitize_mentions ON public.task_comments;
CREATE TRIGGER task_comments_sanitize_mentions
BEFORE INSERT OR UPDATE OF body ON public.task_comments
FOR EACH ROW EXECUTE FUNCTION public.sanitize_mention_body();

DROP TRIGGER IF EXISTS work_comments_sanitize_mentions ON public.work_comments;
CREATE TRIGGER work_comments_sanitize_mentions
BEFORE INSERT OR UPDATE OF body ON public.work_comments
FOR EACH ROW EXECUTE FUNCTION public.sanitize_mention_body();

CREATE OR REPLACE FUNCTION public.bump_message_thread()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.message_threads
     SET last_message_at = NEW.created_at,
         last_message_preview = left(public.clean_mention_tokens(NEW.body), 280),
         updated_at = now()
   WHERE id = NEW.thread_id;

  UPDATE public.message_thread_participants
     SET last_read_at = NEW.created_at
   WHERE thread_id = NEW.thread_id AND user_id = NEW.author_id;

  RETURN NEW;
END;
$$;

-- ---------------------------------------------------------------------------
-- 20260912180706_b6413cc1-4d43-48e3-b12d-135a7b57ea17.sql
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.clean_mention_tokens(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.clean_mention_tokens(text) TO service_role;

REVOKE ALL ON FUNCTION public.sanitize_mention_body() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sanitize_mention_body() TO service_role;

REVOKE ALL ON FUNCTION public.bump_message_thread() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.bump_message_thread() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260912200907_7fdb54bd-f2e1-4557-9248-42755db8106c.sql
-- ---------------------------------------------------------------------------
ALTER TYPE public.task_status ADD VALUE IF NOT EXISTS 'blocked' BEFORE 'done';

-- ---------------------------------------------------------------------------
-- 20260912211709_2195b698-871a-461e-820e-b057ea6aad3c.sql
-- ---------------------------------------------------------------------------
-- Client half of split migration 80.
-- The original statement only configures the MASTER resume cron and is intentionally
-- a no-op on Client databases. Keeping an explicit fragment preserves ordered ledger
-- identity without introducing Control Plane objects.
SELECT 1;

-- ---------------------------------------------------------------------------
-- 20260913134042_7bfb010a-d85e-46a0-89b6-782f1e4f545f.sql
-- ---------------------------------------------------------------------------
CREATE TABLE public.project_job_counters (
  brand_id uuid PRIMARY KEY REFERENCES public.brands(id) ON DELETE CASCADE,
  next_number bigint NOT NULL DEFAULT 1,
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE ON public.project_job_counters TO authenticated;
GRANT ALL ON public.project_job_counters TO service_role;
ALTER TABLE public.project_job_counters ENABLE ROW LEVEL SECURITY;
CREATE POLICY "project_job_counters_read" ON public.project_job_counters
  FOR SELECT TO authenticated
  USING (public.brand_member_role(auth.uid(), brand_id) IS NOT NULL);

ALTER TABLE public.project_jobs
  ADD COLUMN job_number bigint,
  ADD COLUMN estimated_minutes integer;

WITH numbered AS (
  SELECT id, brand_id,
         row_number() OVER (PARTITION BY brand_id ORDER BY created_at, id)::bigint AS seq
  FROM public.project_jobs
)
UPDATE public.project_jobs j
SET job_number = numbered.seq
FROM numbered
WHERE numbered.id = j.id;

INSERT INTO public.project_job_counters (brand_id, next_number)
SELECT brand_id, COALESCE(max(job_number), 0) + 1
FROM public.project_jobs
GROUP BY brand_id
ON CONFLICT (brand_id) DO UPDATE
SET next_number = GREATEST(public.project_job_counters.next_number, EXCLUDED.next_number),
    updated_at = now();

ALTER TABLE public.project_jobs
  ALTER COLUMN job_number SET NOT NULL,
  ADD CONSTRAINT project_jobs_estimated_minutes_nonnegative CHECK (estimated_minutes IS NULL OR estimated_minutes >= 0),
  ADD CONSTRAINT project_jobs_brand_number_unique UNIQUE (brand_id, job_number);

CREATE OR REPLACE FUNCTION public.assign_project_job_number()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _number bigint;
BEGIN
  IF NEW.job_number IS NOT NULL THEN
    RETURN NEW;
  END IF;
  INSERT INTO public.project_job_counters (brand_id, next_number)
  VALUES (NEW.brand_id, 2)
  ON CONFLICT (brand_id) DO UPDATE
    SET next_number = public.project_job_counters.next_number + 1,
        updated_at = now()
  RETURNING next_number - 1 INTO _number;
  NEW.job_number := _number;
  RETURN NEW;
END;
$$;

CREATE TRIGGER project_jobs_assign_number
BEFORE INSERT ON public.project_jobs
FOR EACH ROW EXECUTE FUNCTION public.assign_project_job_number();

CREATE OR REPLACE FUNCTION public.prevent_project_job_number_change()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF NEW.job_number IS DISTINCT FROM OLD.job_number THEN
    RAISE EXCEPTION 'O número do job é imutável';
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER project_jobs_number_immutable
BEFORE UPDATE OF job_number ON public.project_jobs
FOR EACH ROW EXECUTE FUNCTION public.prevent_project_job_number_change();

ALTER TABLE public.work_statuses
  ADD COLUMN task_state public.task_status;

CREATE UNIQUE INDEX work_statuses_brand_scope_name_ci_uidx
  ON public.work_statuses (brand_id, scope, lower(name));

ALTER TABLE public.task_time_entries
  ALTER COLUMN task_id DROP NOT NULL,
  ADD COLUMN job_id uuid REFERENCES public.project_jobs(id) ON DELETE CASCADE,
  ADD CONSTRAINT task_time_entries_one_target CHECK ((task_id IS NOT NULL) <> (job_id IS NOT NULL));

CREATE INDEX task_time_entries_job_idx ON public.task_time_entries (job_id, started_at DESC)
  WHERE job_id IS NOT NULL;

DROP POLICY IF EXISTS "time_entries read via parent task" ON public.task_time_entries;
DROP POLICY IF EXISTS "time_entries own insert via parent task" ON public.task_time_entries;
DROP POLICY IF EXISTS "time_entries own update via parent task" ON public.task_time_entries;
DROP POLICY IF EXISTS "time_entries own delete via parent task" ON public.task_time_entries;

CREATE POLICY "time_entries read via work target" ON public.task_time_entries
  FOR SELECT TO authenticated
  USING (
    (task_id IS NOT NULL AND public.can_access_task(task_id, auth.uid()))
    OR
    (job_id IS NOT NULL AND EXISTS (
      SELECT 1 FROM public.project_jobs j
      WHERE j.id = job_id AND public.can_access_project(j.project_id, auth.uid())
    ))
  );
CREATE POLICY "time_entries own insert via work target" ON public.task_time_entries
  FOR INSERT TO authenticated
  WITH CHECK (
    user_id = auth.uid() AND (
      (task_id IS NOT NULL AND public.can_access_task(task_id, auth.uid()))
      OR
      (job_id IS NOT NULL AND EXISTS (
        SELECT 1 FROM public.project_jobs j
        WHERE j.id = job_id AND public.can_access_project(j.project_id, auth.uid())
      ))
    )
  );
CREATE POLICY "time_entries own update via work target" ON public.task_time_entries
  FOR UPDATE TO authenticated
  USING (user_id = auth.uid())
  WITH CHECK (
    user_id = auth.uid() AND (
      (task_id IS NOT NULL AND public.can_access_task(task_id, auth.uid()))
      OR
      (job_id IS NOT NULL AND EXISTS (
        SELECT 1 FROM public.project_jobs j
        WHERE j.id = job_id AND public.can_access_project(j.project_id, auth.uid())
      ))
    )
  );
CREATE POLICY "time_entries own delete via work target" ON public.task_time_entries
  FOR DELETE TO authenticated
  USING (
    user_id = auth.uid() AND (
      (task_id IS NOT NULL AND public.can_access_task(task_id, auth.uid()))
      OR
      (job_id IS NOT NULL AND EXISTS (
        SELECT 1 FROM public.project_jobs j
        WHERE j.id = job_id AND public.can_access_project(j.project_id, auth.uid())
      ))
    )
  );

CREATE OR REPLACE FUNCTION public.start_job_timer(_job_id uuid, _brand_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  _uid uuid := auth.uid();
  _new_id uuid;
  _now timestamptz := now();
  _project_id uuid;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  SELECT project_id INTO _project_id
  FROM public.project_jobs
  WHERE id = _job_id AND brand_id = _brand_id;
  IF _project_id IS NULL OR NOT public.can_access_project(_project_id, _uid) THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  UPDATE public.task_time_entries
  SET ended_at = _now,
      seconds = GREATEST(0, ROUND(EXTRACT(EPOCH FROM (_now - started_at)))::int),
      minutes = GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (_now - started_at)) / 60.0)::int),
      ended_reason = 'auto'
  WHERE user_id = _uid AND ended_at IS NULL;

  INSERT INTO public.task_time_entries (job_id, user_id, brand_id, started_at, source)
  VALUES (_job_id, _uid, _brand_id, _now, 'timer')
  RETURNING id INTO _new_id;

  INSERT INTO public.activity_events (brand_id, actor_id, entity_type, entity_id, verb, payload)
  VALUES (_brand_id, _uid, 'job', _job_id, 'timer_started', '{}'::jsonb);
  RETURN _new_id;
END;
$$;
REVOKE ALL ON FUNCTION public.start_job_timer(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_job_timer(uuid, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.log_project_job_activity()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE _client_id uuid;
BEGIN
  SELECT client_id INTO _client_id FROM public.projects WHERE id = NEW.project_id;
  IF TG_OP = 'INSERT' THEN
    INSERT INTO public.activity_events (brand_id, client_id, actor_id, entity_type, entity_id, verb, payload)
    VALUES (NEW.brand_id, _client_id, auth.uid(), 'job', NEW.id, 'created', jsonb_build_object('title', NEW.name, 'job_number', NEW.job_number));
  ELSE
    IF OLD.status_id IS DISTINCT FROM NEW.status_id THEN
      INSERT INTO public.activity_events (brand_id, client_id, actor_id, entity_type, entity_id, verb, payload)
      VALUES (NEW.brand_id, _client_id, auth.uid(), 'job', NEW.id, 'status_changed', jsonb_build_object('from', OLD.status_id, 'to', NEW.status_id));
    END IF;
    IF OLD.done_at IS DISTINCT FROM NEW.done_at THEN
      INSERT INTO public.activity_events (brand_id, client_id, actor_id, entity_type, entity_id, verb, payload)
      VALUES (NEW.brand_id, _client_id, auth.uid(), 'job', NEW.id, CASE WHEN NEW.done_at IS NULL THEN 'reopened' ELSE 'completed' END, '{}'::jsonb);
    END IF;
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER project_jobs_activity
AFTER INSERT OR UPDATE ON public.project_jobs
FOR EACH ROW EXECUTE FUNCTION public.log_project_job_activity();

CREATE OR REPLACE FUNCTION public.log_task_activity()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO public.activity_events (brand_id, client_id, actor_id, entity_type, entity_id, verb, payload)
    VALUES (NEW.brand_id, NEW.client_id, NEW.created_by, 'task', NEW.id, 'created', jsonb_build_object('title', NEW.title, 'job_id', NEW.job_id));
  ELSIF OLD.status IS DISTINCT FROM NEW.status OR OLD.status_id IS DISTINCT FROM NEW.status_id THEN
    INSERT INTO public.activity_events (brand_id, client_id, actor_id, entity_type, entity_id, verb, payload)
    VALUES (NEW.brand_id, NEW.client_id, auth.uid(), 'task', NEW.id, 'status_changed', jsonb_build_object('from', OLD.status, 'to', NEW.status, 'status_id', NEW.status_id, 'title', NEW.title, 'job_id', NEW.job_id));
  END IF;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.log_work_timer_stop()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE _client_id uuid;
DECLARE _target_job uuid;
BEGIN
  IF OLD.ended_at IS NULL AND NEW.ended_at IS NOT NULL THEN
    IF NEW.job_id IS NOT NULL THEN
      _target_job := NEW.job_id;
      SELECT p.client_id INTO _client_id FROM public.project_jobs j JOIN public.projects p ON p.id = j.project_id WHERE j.id = NEW.job_id;
    ELSE
      SELECT t.job_id, t.client_id INTO _target_job, _client_id FROM public.tasks t WHERE t.id = NEW.task_id;
    END IF;
    IF _target_job IS NOT NULL THEN
      INSERT INTO public.activity_events (brand_id, client_id, actor_id, entity_type, entity_id, verb, payload)
      VALUES (NEW.brand_id, _client_id, NEW.user_id, 'job', _target_job,
        CASE WHEN NEW.ended_reason = 'pause' THEN 'timer_paused' ELSE 'timer_stopped' END,
        jsonb_build_object('task_id', NEW.task_id, 'seconds', NEW.seconds));
    END IF;
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER work_timer_stop_activity
AFTER UPDATE OF ended_at ON public.task_time_entries
FOR EACH ROW EXECUTE FUNCTION public.log_work_timer_stop();

CREATE TRIGGER project_job_counters_touch
BEFORE UPDATE ON public.project_job_counters
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ---------------------------------------------------------------------------
-- 20260913134209_6fd4e9e8-ecac-4452-a0b1-c3b0c0d6fa7c.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.start_job_timer(uuid, uuid) SECURITY INVOKER;
REVOKE ALL ON FUNCTION public.assign_project_job_number() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.prevent_project_job_number_change() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.log_project_job_activity() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.log_task_activity() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.log_work_timer_stop() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.assign_project_job_number() TO service_role;
GRANT EXECUTE ON FUNCTION public.prevent_project_job_number_change() TO service_role;
GRANT EXECUTE ON FUNCTION public.log_project_job_activity() TO service_role;
GRANT EXECUTE ON FUNCTION public.log_task_activity() TO service_role;
GRANT EXECUTE ON FUNCTION public.log_work_timer_stop() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260913134454_0266c2fd-b44a-4538-be34-5fa1cd1f45fc.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.ensure_default_work_statuses(_brand_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL OR public.brand_member_role(auth.uid(), _brand_id) IS NULL THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  INSERT INTO public.work_statuses (brand_id, scope, name, color, position, is_done, is_default, task_state)
  VALUES
    (_brand_id, 'job', 'Rotina', '#64748b', 0, false, true, null),
    (_brand_id, 'job', 'Em planejamento/briefing', '#0ea5e9', 1, false, false, null),
    (_brand_id, 'job', 'Campanha ativa', '#16a34a', 2, false, false, null),
    (_brand_id, 'job', 'Campanha pausada', '#e0a011', 3, false, false, null),
    (_brand_id, 'job', 'Atendimento', '#8b5cf6', 4, false, false, null),
    (_brand_id, 'job', 'Concluído', '#16a34a', 5, true, false, null),
    (_brand_id, 'task', 'A fazer', '#64748b', 0, false, true, 'todo'),
    (_brand_id, 'task', 'Fazendo', '#0ea5e9', 1, false, false, 'in_progress'),
    (_brand_id, 'task', 'Em revisão', '#e0a011', 2, false, false, 'review'),
    (_brand_id, 'task', 'Bloqueada', '#dc2626', 3, false, false, 'blocked'),
    (_brand_id, 'task', 'Concluída', '#16a34a', 4, true, false, 'done')
  ON CONFLICT (brand_id, scope, lower(name)) DO NOTHING;
END;
$$;
REVOKE ALL ON FUNCTION public.ensure_default_work_statuses(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ensure_default_work_statuses(uuid) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 20260913135506_b0fc90c1-d416-44da-aaad-7093f14caacc.sql
-- ---------------------------------------------------------------------------
-- start_job_timer também registra activity_events, uma tabela deliberadamente
-- sem política de escrita para usuários. SECURITY DEFINER é necessário para que
-- a auditoria seja atômica com o início do timer. A função valida autenticação,
-- vínculo job/marca e acesso ao projeto antes de qualquer escrita.
ALTER FUNCTION public.start_job_timer(uuid, uuid) SECURITY DEFINER;
REVOKE ALL ON FUNCTION public.start_job_timer(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_job_timer(uuid, uuid) TO authenticated, service_role;

CREATE INDEX IF NOT EXISTS work_statuses_brand_task_state_idx
  ON public.work_statuses (brand_id, task_state)
  WHERE task_state IS NOT NULL;

-- ---------------------------------------------------------------------------
-- 20260913135541_773dbcaa-c9fa-481d-a2ee-e404cbcc275e.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.start_job_timer(_job_id uuid, _brand_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  _uid uuid := auth.uid();
  _new_id uuid;
  _now timestamptz := now();
  _project_id uuid;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'Unauthenticated'; END IF;
  SELECT project_id INTO _project_id
  FROM public.project_jobs
  WHERE id = _job_id AND brand_id = _brand_id;
  IF _project_id IS NULL OR NOT public.can_access_project(_project_id, _uid) THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  UPDATE public.task_time_entries
  SET ended_at = _now,
      seconds = GREATEST(0, ROUND(EXTRACT(EPOCH FROM (_now - started_at)))::int),
      minutes = GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (_now - started_at)) / 60.0)::int),
      ended_reason = 'auto'
  WHERE user_id = _uid AND ended_at IS NULL;

  INSERT INTO public.task_time_entries (job_id, user_id, brand_id, started_at, source)
  VALUES (_job_id, _uid, _brand_id, _now, 'timer')
  RETURNING id INTO _new_id;
  RETURN _new_id;
END;
$$;
REVOKE ALL ON FUNCTION public.start_job_timer(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_job_timer(uuid, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.log_work_timer_start()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE _client_id uuid;
DECLARE _target_job uuid;
BEGIN
  IF NEW.source = 'timer' THEN
    IF NEW.job_id IS NOT NULL THEN
      _target_job := NEW.job_id;
      SELECT p.client_id INTO _client_id
      FROM public.project_jobs j
      JOIN public.projects p ON p.id = j.project_id
      WHERE j.id = NEW.job_id;
    ELSE
      SELECT t.job_id, t.client_id INTO _target_job, _client_id
      FROM public.tasks t WHERE t.id = NEW.task_id;
    END IF;
    IF _target_job IS NOT NULL THEN
      INSERT INTO public.activity_events (brand_id, client_id, actor_id, entity_type, entity_id, verb, payload)
      VALUES (NEW.brand_id, _client_id, NEW.user_id, 'job', _target_job, 'timer_started',
        jsonb_build_object('entry_id', NEW.id, 'task_id', NEW.task_id));
    END IF;
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.log_work_timer_start() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.log_work_timer_start() TO service_role;

DROP TRIGGER IF EXISTS task_time_entries_activity_start ON public.task_time_entries;
CREATE TRIGGER task_time_entries_activity_start
AFTER INSERT ON public.task_time_entries
FOR EACH ROW EXECUTE FUNCTION public.log_work_timer_start();

-- ---------------------------------------------------------------------------
-- 20260913135703_5a3a54a2-9841-4087-9370-bdb91aa1c64b.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.seed_default_work_statuses_for_brand()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.work_statuses (brand_id, scope, name, color, position, is_done, is_default, task_state)
  VALUES
    (NEW.id, 'job', 'Rotina', '#64748b', 0, false, true, null),
    (NEW.id, 'job', 'Em planejamento/briefing', '#0ea5e9', 1, false, false, null),
    (NEW.id, 'job', 'Campanha ativa', '#16a34a', 2, false, false, null),
    (NEW.id, 'job', 'Campanha pausada', '#e0a011', 3, false, false, null),
    (NEW.id, 'job', 'Atendimento', '#8b5cf6', 4, false, false, null),
    (NEW.id, 'job', 'Concluído', '#16a34a', 5, true, false, null),
    (NEW.id, 'task', 'A fazer', '#64748b', 0, false, true, 'todo'),
    (NEW.id, 'task', 'Fazendo', '#0ea5e9', 1, false, false, 'in_progress'),
    (NEW.id, 'task', 'Em revisão', '#e0a011', 2, false, false, 'review'),
    (NEW.id, 'task', 'Bloqueada', '#dc2626', 3, false, false, 'blocked'),
    (NEW.id, 'task', 'Concluída', '#16a34a', 4, true, false, 'done')
  ON CONFLICT (brand_id, scope, lower(name)) DO NOTHING;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.seed_default_work_statuses_for_brand() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.seed_default_work_statuses_for_brand() TO service_role;

DROP TRIGGER IF EXISTS brands_seed_default_work_statuses ON public.brands;
CREATE TRIGGER brands_seed_default_work_statuses
AFTER INSERT ON public.brands
FOR EACH ROW EXECUTE FUNCTION public.seed_default_work_statuses_for_brand();

-- ---------------------------------------------------------------------------
-- 20260913141200_0663bffc-8419-4e99-8680-0003cd8d5eb2.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.duplicate_project_job(_job_id uuid, _brand_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  _uid uuid := auth.uid();
  _source public.project_jobs%ROWTYPE;
  _new_job_id uuid;
  _next_position integer;
BEGIN
  IF _uid IS NULL THEN
    RAISE EXCEPTION 'Unauthenticated';
  END IF;

  SELECT * INTO _source
  FROM public.project_jobs
  WHERE id = _job_id
    AND brand_id = _brand_id;

  IF _source.id IS NULL OR NOT public.can_access_project(_source.project_id, _uid) THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  SELECT COALESCE(MAX(position), -1) + 1 INTO _next_position
  FROM public.project_jobs
  WHERE project_id = _source.project_id;

  INSERT INTO public.project_jobs (
    project_id, brand_id, name, description, color, position,
    assignee_id, start_date, due_at, status_id, estimated_minutes
  ) VALUES (
    _source.project_id, _source.brand_id, _source.name || ' (cópia)',
    _source.description, _source.color, _next_position,
    _source.assignee_id, _source.start_date, _source.due_at,
    _source.status_id, _source.estimated_minutes
  )
  RETURNING id INTO _new_job_id;

  INSERT INTO public.tasks (
    brand_id, client_id, project_id, job_id, title, description,
    status, priority, assignee_id, due_at, start_date, status_id,
    done, done_at, estimated_minutes, total_minutes, position, created_by
  )
  SELECT
    brand_id, client_id, project_id, _new_job_id, title, description,
    status, priority, assignee_id, due_at, start_date, status_id,
    done, CASE WHEN done THEN now() ELSE NULL END,
    estimated_minutes, 0, position, _uid
  FROM public.tasks
  WHERE job_id = _source.id
    AND brand_id = _brand_id
    AND archived_at IS NULL
  ORDER BY position, created_at;

  RETURN _new_job_id;
END;
$$;
REVOKE ALL ON FUNCTION public.duplicate_project_job(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.duplicate_project_job(uuid, uuid) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.ensure_default_work_statuses(_brand_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL OR public.brand_member_role(auth.uid(), _brand_id) IS NULL THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  INSERT INTO public.work_statuses (brand_id, scope, name, color, position, is_done, is_default, task_state)
  VALUES
    (_brand_id, 'job', 'Não iniciado', '#64748b', 10, false, false, null),
    (_brand_id, 'job', 'Em andamento', '#0ea5e9', 11, false, false, null),
    (_brand_id, 'job', 'Em revisão', '#e0a011', 12, false, false, null),
    (_brand_id, 'job', 'Bloqueado', '#dc2626', 13, false, false, null),
    (_brand_id, 'job', 'Concluído', '#16a34a', 14, true, false, null),
    (_brand_id, 'job', 'Rotina', '#64748b', 0, false, true, null),
    (_brand_id, 'job', 'Em planejamento/briefing', '#0ea5e9', 1, false, false, null),
    (_brand_id, 'job', 'Campanha ativa', '#16a34a', 2, false, false, null),
    (_brand_id, 'job', 'Campanha pausada', '#e0a011', 3, false, false, null),
    (_brand_id, 'job', 'Atendimento', '#8b5cf6', 4, false, false, null),
    (_brand_id, 'task', 'A fazer', '#64748b', 0, false, true, 'todo'),
    (_brand_id, 'task', 'Fazendo', '#0ea5e9', 1, false, false, 'in_progress'),
    (_brand_id, 'task', 'Em revisão', '#e0a011', 2, false, false, 'review'),
    (_brand_id, 'task', 'Bloqueada', '#dc2626', 3, false, false, 'blocked'),
    (_brand_id, 'task', 'Concluída', '#16a34a', 4, true, false, 'done')
  ON CONFLICT (brand_id, scope, lower(name)) DO NOTHING;
END;
$$;

CREATE OR REPLACE FUNCTION public.seed_default_work_statuses_for_brand()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.work_statuses (brand_id, scope, name, color, position, is_done, is_default, task_state)
  VALUES
    (NEW.id, 'job', 'Não iniciado', '#64748b', 10, false, false, null),
    (NEW.id, 'job', 'Em andamento', '#0ea5e9', 11, false, false, null),
    (NEW.id, 'job', 'Em revisão', '#e0a011', 12, false, false, null),
    (NEW.id, 'job', 'Bloqueado', '#dc2626', 13, false, false, null),
    (NEW.id, 'job', 'Concluído', '#16a34a', 14, true, false, null),
    (NEW.id, 'job', 'Rotina', '#64748b', 0, false, true, null),
    (NEW.id, 'job', 'Em planejamento/briefing', '#0ea5e9', 1, false, false, null),
    (NEW.id, 'job', 'Campanha ativa', '#16a34a', 2, false, false, null),
    (NEW.id, 'job', 'Campanha pausada', '#e0a011', 3, false, false, null),
    (NEW.id, 'job', 'Atendimento', '#8b5cf6', 4, false, false, null),
    (NEW.id, 'task', 'A fazer', '#64748b', 0, false, true, 'todo'),
    (NEW.id, 'task', 'Fazendo', '#0ea5e9', 1, false, false, 'in_progress'),
    (NEW.id, 'task', 'Em revisão', '#e0a011', 2, false, false, 'review'),
    (NEW.id, 'task', 'Bloqueada', '#dc2626', 3, false, false, 'blocked'),
    (NEW.id, 'task', 'Concluída', '#16a34a', 4, true, false, 'done')
  ON CONFLICT (brand_id, scope, lower(name)) DO NOTHING;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.seed_default_work_statuses_for_brand() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.seed_default_work_statuses_for_brand() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260913142809_b0fea0d7-9a8c-4776-9c71-b2ee29e1ca24.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.ensure_default_work_statuses(_brand_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL OR public.brand_member_role(auth.uid(), _brand_id) IS NULL THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  INSERT INTO public.work_statuses (brand_id, scope, name, color, position, is_done, is_default, task_state)
  VALUES
    (_brand_id, 'project', 'Rascunho', '#64748b', 0, false, true, null),
    (_brand_id, 'project', 'Em planejamento', '#0ea5e9', 1, false, false, null),
    (_brand_id, 'project', 'Ativa', '#16a34a', 2, false, false, null),
    (_brand_id, 'project', 'Pausada', '#e0a011', 3, false, false, null),
    (_brand_id, 'project', 'Aguardando cliente', '#8b5cf6', 4, false, false, null),
    (_brand_id, 'project', 'Concluído', '#16a34a', 5, true, false, null),
    (_brand_id, 'job', 'Não iniciado', '#64748b', 10, false, false, null),
    (_brand_id, 'job', 'Em andamento', '#0ea5e9', 11, false, false, null),
    (_brand_id, 'job', 'Em revisão', '#e0a011', 12, false, false, null),
    (_brand_id, 'job', 'Bloqueado', '#dc2626', 13, false, false, null),
    (_brand_id, 'job', 'Concluído', '#16a34a', 14, true, false, null),
    (_brand_id, 'job', 'Rotina', '#64748b', 0, false, true, null),
    (_brand_id, 'job', 'Em planejamento/briefing', '#0ea5e9', 1, false, false, null),
    (_brand_id, 'job', 'Campanha ativa', '#16a34a', 2, false, false, null),
    (_brand_id, 'job', 'Campanha pausada', '#e0a011', 3, false, false, null),
    (_brand_id, 'job', 'Atendimento', '#8b5cf6', 4, false, false, null),
    (_brand_id, 'task', 'A fazer', '#64748b', 0, false, true, 'todo'),
    (_brand_id, 'task', 'Fazendo', '#0ea5e9', 1, false, false, 'in_progress'),
    (_brand_id, 'task', 'Em revisão', '#e0a011', 2, false, false, 'review'),
    (_brand_id, 'task', 'Bloqueada', '#dc2626', 3, false, false, 'blocked'),
    (_brand_id, 'task', 'Concluída', '#16a34a', 4, true, false, 'done')
  ON CONFLICT (brand_id, scope, lower(name)) DO NOTHING;
END;
$$;

CREATE OR REPLACE FUNCTION public.seed_default_work_statuses_for_brand()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.work_statuses (brand_id, scope, name, color, position, is_done, is_default, task_state)
  VALUES
    (NEW.id, 'project', 'Rascunho', '#64748b', 0, false, true, null),
    (NEW.id, 'project', 'Em planejamento', '#0ea5e9', 1, false, false, null),
    (NEW.id, 'project', 'Ativa', '#16a34a', 2, false, false, null),
    (NEW.id, 'project', 'Pausada', '#e0a011', 3, false, false, null),
    (NEW.id, 'project', 'Aguardando cliente', '#8b5cf6', 4, false, false, null),
    (NEW.id, 'project', 'Concluído', '#16a34a', 5, true, false, null),
    (NEW.id, 'job', 'Não iniciado', '#64748b', 10, false, false, null),
    (NEW.id, 'job', 'Em andamento', '#0ea5e9', 11, false, false, null),
    (NEW.id, 'job', 'Em revisão', '#e0a011', 12, false, false, null),
    (NEW.id, 'job', 'Bloqueado', '#dc2626', 13, false, false, null),
    (NEW.id, 'job', 'Concluído', '#16a34a', 14, true, false, null),
    (NEW.id, 'job', 'Rotina', '#64748b', 0, false, true, null),
    (NEW.id, 'job', 'Em planejamento/briefing', '#0ea5e9', 1, false, false, null),
    (NEW.id, 'job', 'Campanha ativa', '#16a34a', 2, false, false, null),
    (NEW.id, 'job', 'Campanha pausada', '#e0a011', 3, false, false, null),
    (NEW.id, 'job', 'Atendimento', '#8b5cf6', 4, false, false, null),
    (NEW.id, 'task', 'A fazer', '#64748b', 0, false, true, 'todo'),
    (NEW.id, 'task', 'Fazendo', '#0ea5e9', 1, false, false, 'in_progress'),
    (NEW.id, 'task', 'Em revisão', '#e0a011', 2, false, false, 'review'),
    (NEW.id, 'task', 'Bloqueada', '#dc2626', 3, false, false, 'blocked'),
    (NEW.id, 'task', 'Concluída', '#16a34a', 4, true, false, 'done')
  ON CONFLICT (brand_id, scope, lower(name)) DO NOTHING;
  RETURN NEW;
END;
$$;

-- ---------------------------------------------------------------------------
-- 20260913144106_c2e77643-8d15-4ae9-b398-390fd6dcf01a.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.ensure_default_work_statuses(_brand_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL OR public.brand_member_role(auth.uid(), _brand_id) IS NULL THEN
    RAISE EXCEPTION 'Forbidden';
  END IF;

  INSERT INTO public.work_statuses (brand_id, scope, name, color, position, is_done, is_default, task_state)
  VALUES
    (_brand_id, 'project', 'Rascunho', '#64748b', 0, false, true, null),
    (_brand_id, 'project', 'Em planejamento', '#0ea5e9', 1, false, false, null),
    (_brand_id, 'project', 'Ativa', '#16a34a', 2, false, false, null),
    (_brand_id, 'project', 'Pausada', '#e0a011', 3, false, false, null),
    (_brand_id, 'project', 'Aguardando cliente', '#8b5cf6', 4, false, false, null),
    (_brand_id, 'project', 'Concluído', '#16a34a', 5, true, false, null),
    (_brand_id, 'job', 'Não iniciado', '#64748b', 0, false, true, null),
    (_brand_id, 'job', 'Em andamento', '#0ea5e9', 1, false, false, null),
    (_brand_id, 'job', 'Em revisão', '#e0a011', 2, false, false, null),
    (_brand_id, 'job', 'Bloqueado', '#dc2626', 3, false, false, null),
    (_brand_id, 'job', 'Concluído', '#16a34a', 4, true, false, null),
    (_brand_id, 'task', 'A fazer', '#64748b', 0, false, true, 'todo'),
    (_brand_id, 'task', 'Fazendo', '#0ea5e9', 1, false, false, 'in_progress'),
    (_brand_id, 'task', 'Em revisão', '#e0a011', 2, false, false, 'review'),
    (_brand_id, 'task', 'Bloqueada', '#dc2626', 3, false, false, 'blocked'),
    (_brand_id, 'task', 'Concluída', '#16a34a', 4, true, false, 'done')
  ON CONFLICT (brand_id, scope, lower(name)) DO UPDATE
  SET color = EXCLUDED.color,
      position = EXCLUDED.position,
      is_done = EXCLUDED.is_done,
      is_default = EXCLUDED.is_default,
      task_state = EXCLUDED.task_state;
END;
$$;

CREATE OR REPLACE FUNCTION public.seed_default_work_statuses_for_brand()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.work_statuses (brand_id, scope, name, color, position, is_done, is_default, task_state)
  VALUES
    (NEW.id, 'project', 'Rascunho', '#64748b', 0, false, true, null),
    (NEW.id, 'project', 'Em planejamento', '#0ea5e9', 1, false, false, null),
    (NEW.id, 'project', 'Ativa', '#16a34a', 2, false, false, null),
    (NEW.id, 'project', 'Pausada', '#e0a011', 3, false, false, null),
    (NEW.id, 'project', 'Aguardando cliente', '#8b5cf6', 4, false, false, null),
    (NEW.id, 'project', 'Concluído', '#16a34a', 5, true, false, null),
    (NEW.id, 'job', 'Não iniciado', '#64748b', 0, false, true, null),
    (NEW.id, 'job', 'Em andamento', '#0ea5e9', 1, false, false, null),
    (NEW.id, 'job', 'Em revisão', '#e0a011', 2, false, false, null),
    (NEW.id, 'job', 'Bloqueado', '#dc2626', 3, false, false, null),
    (NEW.id, 'job', 'Concluído', '#16a34a', 4, true, false, null),
    (NEW.id, 'task', 'A fazer', '#64748b', 0, false, true, 'todo'),
    (NEW.id, 'task', 'Fazendo', '#0ea5e9', 1, false, false, 'in_progress'),
    (NEW.id, 'task', 'Em revisão', '#e0a011', 2, false, false, 'review'),
    (NEW.id, 'task', 'Bloqueada', '#dc2626', 3, false, false, 'blocked'),
    (NEW.id, 'task', 'Concluída', '#16a34a', 4, true, false, 'done')
  ON CONFLICT (brand_id, scope, lower(name)) DO NOTHING;
  RETURN NEW;
END;
$$;

DO $$
DECLARE
  brand record;
  source_status record;
  target_id uuid;
  target_name text;
BEGIN
  FOR brand IN SELECT id FROM public.brands LOOP
    INSERT INTO public.work_statuses (brand_id, scope, name, color, position, is_done, is_default, task_state)
    VALUES
      (brand.id, 'job', 'Não iniciado', '#64748b', 0, false, true, null),
      (brand.id, 'job', 'Em andamento', '#0ea5e9', 1, false, false, null),
      (brand.id, 'job', 'Em revisão', '#e0a011', 2, false, false, null),
      (brand.id, 'job', 'Bloqueado', '#dc2626', 3, false, false, null),
      (brand.id, 'job', 'Concluído', '#16a34a', 4, true, false, null)
    ON CONFLICT (brand_id, scope, lower(name)) DO UPDATE
    SET color = EXCLUDED.color,
        position = EXCLUDED.position,
        is_done = EXCLUDED.is_done,
        is_default = EXCLUDED.is_default;

    FOR source_status IN
      SELECT id, name
      FROM public.work_statuses
      WHERE brand_id = brand.id
        AND scope = 'job'
        AND lower(name) IN ('rotina', 'em planejamento/briefing', 'campanha ativa', 'campanha pausada', 'atendimento')
    LOOP
      target_name := CASE lower(source_status.name)
        WHEN 'rotina' THEN 'Não iniciado'
        WHEN 'campanha pausada' THEN 'Bloqueado'
        ELSE 'Em andamento'
      END;

      SELECT id INTO target_id
      FROM public.work_statuses
      WHERE brand_id = brand.id AND scope = 'job' AND lower(name) = lower(target_name)
      LIMIT 1;

      UPDATE public.project_jobs SET status_id = target_id WHERE status_id = source_status.id;
      DELETE FROM public.work_statuses WHERE id = source_status.id;
    END LOOP;
  END LOOP;
END;
$$;

-- ---------------------------------------------------------------------------
-- 20260913144148_2a8c5ef9-bc2a-4333-8a91-e9aba5b6fc7a.sql
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.seed_default_work_statuses_for_brand() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.seed_default_work_statuses_for_brand() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260914011122_99aa7238-a037-4807-b453-0a7c69deed44.sql
-- ---------------------------------------------------------------------------
-- INCIDENT HOTFIX: table-owner capabilities bypass or sit outside row-level policies.
-- Remove them explicitly from anon on sensitive operational tables.
REVOKE TRUNCATE, TRIGGER, REFERENCES ON TABLE
  public.evolution_events,
  public.evolution_instances,
  public.installation,
  public.whatsapp_recipients
FROM anon;

-- Prevent future tables created by the main database owner from inheriting
-- these capabilities for anonymous callers.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE TRUNCATE, TRIGGER, REFERENCES ON TABLES FROM anon;

-- Preserve anonymous schema access required by intentionally public RPCs.
GRANT USAGE ON SCHEMA public TO anon;

-- ---------------------------------------------------------------------------
-- 20260914012337_612e5403-24d2-459c-8d67-c7566125bac4.sql
-- ---------------------------------------------------------------------------
DO $migration$
DECLARE
  _table regclass;
BEGIN
  FOR _table IN
    SELECT c.oid::regclass
    FROM pg_class AS c
    JOIN pg_namespace AS n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relkind IN ('r', 'p')
      AND c.relowner = 'postgres'::regrole
  LOOP
    EXECUTE format(
      'REVOKE MAINTAIN, TRUNCATE, TRIGGER, REFERENCES ON TABLE %s FROM anon',
      _table
    );
  END LOOP;
END
$migration$;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE MAINTAIN, TRUNCATE, TRIGGER, REFERENCES ON TABLES FROM anon;

GRANT USAGE ON SCHEMA public TO anon;
GRANT SELECT ON TABLE public.installation TO anon;

-- ---------------------------------------------------------------------------
-- 20260914012526_d1546010-138e-4960-9225-a6af07398f29.sql
-- ---------------------------------------------------------------------------
DO $verify$
DECLARE
  _dangerous_count bigint;
BEGIN
  SELECT count(*)
    INTO _dangerous_count
  FROM pg_class AS c
  JOIN pg_namespace AS n ON n.oid = c.relnamespace
  CROSS JOIN LATERAL aclexplode(c.relacl) AS a
  WHERE n.nspname = 'public'
    AND c.relkind IN ('r', 'p')
    AND a.grantee = 'anon'::regrole
    AND a.privilege_type IN ('MAINTAIN', 'TRUNCATE', 'TRIGGER', 'REFERENCES');

  IF _dangerous_count <> 0 THEN
    RAISE EXCEPTION 'A contenção deixou % concessões administrativas anônimas', _dangerous_count;
  END IF;

  IF NOT has_table_privilege('anon', 'public.installation', 'SELECT') THEN
    RAISE EXCEPTION 'A leitura pública intencional de installation foi removida';
  END IF;
END
$verify$;

-- ---------------------------------------------------------------------------
-- 20260920133109_1aec88a7-bd4d-45fe-a8b6-5b7be92ac9b4.sql
-- ---------------------------------------------------------------------------
CREATE TABLE public.system_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  occurred_at timestamptz NOT NULL DEFAULT now(),
  severity text NOT NULL CHECK (severity IN ('info', 'warning', 'error', 'success')),
  category text NOT NULL CHECK (category IN ('email', 'cron', 'webhook', 'ai', 'integration', 'installation', 'system')),
  source text NOT NULL CHECK (length(source) BETWEEN 1 AND 80),
  operation text NOT NULL CHECK (length(operation) BETWEEN 1 AND 120),
  outcome text NOT NULL CHECK (outcome IN ('success', 'warning', 'error', 'skipped')),
  error_code text CHECK (error_code IS NULL OR length(error_code) <= 80),
  message text NOT NULL CHECK (length(message) BETWEEN 1 AND 500),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid REFERENCES public.clients(id) ON DELETE SET NULL,
  actor_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  correlation_id text CHECK (correlation_id IS NULL OR length(correlation_id) <= 120),
  attempt integer CHECK (attempt IS NULL OR attempt > 0),
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  CONSTRAINT system_events_metadata_object CHECK (jsonb_typeof(metadata) = 'object')
);
GRANT SELECT ON public.system_events TO authenticated;
GRANT ALL ON public.system_events TO service_role;
REVOKE ALL ON public.system_events FROM anon;
ALTER TABLE public.system_events ENABLE ROW LEVEL SECURITY;
CREATE POLICY system_events_owner_admin_read ON public.system_events FOR SELECT TO authenticated USING (public.is_super_admin(auth.uid()) OR public.app_access_role(auth.uid(), brand_id) = 'admin');
CREATE INDEX system_events_brand_time_idx ON public.system_events (brand_id, occurred_at DESC);
CREATE INDEX system_events_brand_severity_time_idx ON public.system_events (brand_id, severity, occurred_at DESC);
CREATE INDEX system_events_brand_category_time_idx ON public.system_events (brand_id, category, occurred_at DESC);
CREATE INDEX system_events_client_time_idx ON public.system_events (client_id, occurred_at DESC) WHERE client_id IS NOT NULL;
CREATE INDEX system_events_correlation_idx ON public.system_events (correlation_id) WHERE correlation_id IS NOT NULL;
CREATE OR REPLACE FUNCTION public.system_events_guard_scope() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$ BEGIN IF NEW.client_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.clients c WHERE c.id = NEW.client_id AND c.brand_id = NEW.brand_id) THEN RAISE EXCEPTION 'system_events: cliente fora do workspace'; END IF; RETURN NEW; END; $$;
CREATE TRIGGER system_events_guard_scope_trg BEFORE INSERT ON public.system_events FOR EACH ROW EXECUTE FUNCTION public.system_events_guard_scope();
CREATE OR REPLACE FUNCTION public.purge_system_events_90d() RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$ DECLARE deleted_count integer; BEGIN DELETE FROM public.system_events WHERE occurred_at < now() - interval '90 days'; GET DIAGNOSTICS deleted_count = ROW_COUNT; RETURN deleted_count; END; $$;
REVOKE ALL ON FUNCTION public.purge_system_events_90d() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.purge_system_events_90d() TO service_role;
DO $$ BEGIN IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN PERFORM cron.unschedule('system-events-retention-90d') WHERE EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'system-events-retention-90d'); PERFORM cron.schedule('system-events-retention-90d', '35 3 * * *', 'SELECT public.purge_system_events_90d();'); END IF; END; $$;
COMMENT ON TABLE public.system_events IS 'Eventos operacionais sanitizados, append-only para usuários e retidos por 90 dias.';

-- ---------------------------------------------------------------------------
-- 20260920135809_c8f58682-011e-4b63-8c84-b83ace82b0b1.sql
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.system_events_guard_scope() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.system_events_guard_scope() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260922184517_aa87cc29-01ee-4bb2-8826-d023128ba151.sql
-- ---------------------------------------------------------------------------
CREATE TABLE public.installation_email_credentials (
  id boolean PRIMARY KEY DEFAULT true CHECK (id),
  provider text NOT NULL DEFAULT 'resend' CHECK (provider = 'resend'),
  ciphertext text NOT NULL,
  masked text NOT NULL,
  validation_status text NOT NULL DEFAULT 'pending'
    CHECK (validation_status IN ('pending', 'ready', 'action_required')),
  validation_code text,
  verified_at timestamptz,
  updated_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

GRANT ALL ON public.installation_email_credentials TO service_role;

ALTER TABLE public.installation_email_credentials ENABLE ROW LEVEL SECURITY;

CREATE TRIGGER installation_email_credentials_touch_updated_at
BEFORE UPDATE ON public.installation_email_credentials
FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

WITH legacy AS (
  SELECT
    min(ciphertext) AS ciphertext,
    min(masked) AS masked,
    min(nullif(trim(metadata->>'handle'), '')) AS sender,
    (array_agg(updated_by ORDER BY updated_at DESC NULLS LAST))[1] AS updated_by,
    count(*) AS total
  FROM public.brand_api_credentials
  WHERE provider = 'resend'
)
INSERT INTO public.installation_email_credentials (
  id, provider, ciphertext, masked, validation_status, validation_code, updated_by
)
SELECT true, 'resend', ciphertext, masked, 'pending', 'validacao_pendente', updated_by
FROM legacy
WHERE total = 1
  AND ciphertext IS NOT NULL
  AND sender ~* '^(?:[^<>]+<)?[^[:space:]<>@]+@[^[:space:]<>@]+\.[^[:space:]<>@]+>?$'
ON CONFLICT (id) DO NOTHING;

WITH legacy AS (
  SELECT min(nullif(trim(metadata->>'handle'), '')) AS sender, count(*) AS total
  FROM public.brand_api_credentials
  WHERE provider = 'resend'
)
UPDATE public.installation
SET email_from = CASE
      WHEN legacy.sender LIKE '%<%>' THEN substring(legacy.sender FROM '<([^>]+)>')
      ELSE legacy.sender
    END,
    email_from_name = CASE
      WHEN legacy.sender LIKE '%<%>' THEN nullif(trim(split_part(legacy.sender, '<', 1)), '')
      ELSE email_from_name
    END,
    updated_at = now()
FROM legacy
WHERE installation.id = true
  AND legacy.total = 1
  AND legacy.sender ~* '^(?:[^<>]+<)?[^[:space:]<>@]+@[^[:space:]<>@]+\.[^[:space:]<>@]+>?$'
  AND nullif(trim(installation.email_from), '') IS NULL;

CREATE OR REPLACE FUNCTION public.save_installation_email_configuration(
  _ciphertext text,
  _masked text,
  _email_from text,
  _email_from_name text,
  _validation_status text,
  _validation_code text,
  _verified_at timestamptz,
  _updated_by uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF _validation_status NOT IN ('pending', 'ready', 'action_required') THEN
    RAISE EXCEPTION 'Estado de validação inválido' USING ERRCODE = '22023';
  END IF;

  UPDATE public.installation
  SET email_from = _email_from,
      email_from_name = nullif(trim(_email_from_name), ''),
      updated_at = now()
  WHERE id = true;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Configuração da instalação não encontrada' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.installation_email_credentials (
    id, provider, ciphertext, masked, validation_status, validation_code,
    verified_at, updated_by
  ) VALUES (
    true, 'resend', _ciphertext, _masked, _validation_status, _validation_code,
    _verified_at, _updated_by
  )
  ON CONFLICT (id) DO UPDATE SET
    ciphertext = EXCLUDED.ciphertext,
    masked = EXCLUDED.masked,
    validation_status = EXCLUDED.validation_status,
    validation_code = EXCLUDED.validation_code,
    verified_at = EXCLUDED.verified_at,
    updated_by = EXCLUDED.updated_by,
    updated_at = now();
END;
$$;

REVOKE ALL ON FUNCTION public.save_installation_email_configuration(text,text,text,text,text,text,timestamptz,uuid)
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.save_installation_email_configuration(text,text,text,text,text,text,timestamptz,uuid)
TO service_role;

CREATE OR REPLACE FUNCTION public.remove_installation_email_configuration()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  DELETE FROM public.installation_email_credentials WHERE id = true;
  UPDATE public.installation
  SET email_from = NULL, email_from_name = NULL, updated_at = now()
  WHERE id = true;
END;
$$;

REVOKE ALL ON FUNCTION public.remove_installation_email_configuration()
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.remove_installation_email_configuration()
TO service_role;

-- ---------------------------------------------------------------------------
-- 20260922185232_3e76c535-1f3b-4088-b6e8-b3ac25cd067a.sql
-- ---------------------------------------------------------------------------
CREATE POLICY "installation_email_credentials_no_direct_access"
ON public.installation_email_credentials
FOR ALL
TO anon, authenticated
USING (false)
WITH CHECK (false);

-- ---------------------------------------------------------------------------
-- 20260923110105_11162a73-21e7-4751-aeff-cceae78fd5fa.sql
-- ---------------------------------------------------------------------------
-- Resend institucional: hardening retroativo e preventivo.
--
-- Esta migration é deliberadamente idempotente: corrige instalações que
-- receberam parcialmente o pacote de e-mail sem tocar na credencial cifrada,
-- no remetente, no domínio ou no histórico.
DO $email_credentials_hardening$
BEGIN
  IF to_regclass('public.installation_email_credentials') IS NOT NULL THEN
    REVOKE ALL ON TABLE public.installation_email_credentials FROM PUBLIC, anon, authenticated;
    GRANT ALL ON TABLE public.installation_email_credentials TO service_role;

    ALTER TABLE public.installation_email_credentials ENABLE ROW LEVEL SECURITY;

    DROP POLICY IF EXISTS installation_email_credentials_no_direct_access
      ON public.installation_email_credentials;
    CREATE POLICY installation_email_credentials_no_direct_access
      ON public.installation_email_credentials
      FOR ALL
      TO anon, authenticated
      USING (false)
      WITH CHECK (false);
  END IF;

  IF to_regprocedure('public.save_installation_email_configuration(text,text,text,text,text,text,timestamptz,uuid)') IS NOT NULL THEN
    REVOKE ALL ON FUNCTION public.save_installation_email_configuration(text,text,text,text,text,text,timestamptz,uuid)
      FROM PUBLIC, anon, authenticated;
    GRANT EXECUTE ON FUNCTION public.save_installation_email_configuration(text,text,text,text,text,text,timestamptz,uuid)
      TO service_role;
  END IF;

  IF to_regprocedure('public.remove_installation_email_configuration()') IS NOT NULL THEN
    REVOKE ALL ON FUNCTION public.remove_installation_email_configuration()
      FROM PUBLIC, anon, authenticated;
    GRANT EXECUTE ON FUNCTION public.remove_installation_email_configuration()
      TO service_role;
  END IF;
END;
$email_credentials_hardening$;

-- Novas tabelas passam a exigir grants explícitos na própria migration.
-- Isso impede que segredos futuros herdem permissões amplas silenciosamente.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated;

GRANT USAGE ON SCHEMA public TO anon, authenticated;

-- ---------------------------------------------------------------------------
-- 20260924185816_4cbb5fb4-d018-4392-b24f-44c4dabcc2c3.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.sanitize_mention_body()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  NEW.body := public.clean_mention_tokens(NEW.body);
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.clean_mention_tokens(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.clean_mention_tokens(text) TO service_role;

REVOKE ALL ON FUNCTION public.sanitize_mention_body() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.sanitize_mention_body() TO service_role;

-- ---------------------------------------------------------------------------
-- 20260925005926_294912da-2c88-4927-9af7-98c2e524c156.sql
-- ---------------------------------------------------------------------------
DO $migration$
DECLARE
  candidate record;
  parsed jsonb;
  extracted text;
  corrected_count integer := 0;
BEGIN
  FOR candidate IN
    SELECT id, design_brief
    FROM public.posts
    WHERE design_brief IS NOT NULL
      AND btrim(design_brief) ~ '^\{\s*"visual_direction"\s*:'
  LOOP
    parsed := NULL;
    extracted := NULL;

    BEGIN
      parsed := btrim(candidate.design_brief)::jsonb;
    EXCEPTION WHEN invalid_text_representation THEN
      parsed := NULL;
    END;

    IF parsed IS NOT NULL
       AND jsonb_typeof(parsed) = 'object'
       AND jsonb_object_length(parsed) = 1
       AND jsonb_typeof(parsed->'visual_direction') = 'string'
       AND length(btrim(parsed->>'visual_direction')) >= 20 THEN
      extracted := btrim(parsed->>'visual_direction');
    ELSIF btrim(candidate.design_brief) ~ '^\{\s*"visual_direction"\s*:\s*"[\s\S]*"\s*\}$'
       AND btrim(candidate.design_brief) !~ '"\s*,\s*"[^"\r\n]+"\s*:' THEN
      extracted := btrim(
        substring(
          btrim(candidate.design_brief)
          from '^\{\s*"visual_direction"\s*:\s*"([\s\S]*)"\s*\}$'
        )
      );
      IF length(coalesce(extracted, '')) < 20 THEN
        extracted := NULL;
      END IF;
    END IF;

    IF extracted IS NOT NULL AND extracted IS DISTINCT FROM candidate.design_brief THEN
      UPDATE public.posts
      SET design_brief = extracted
      WHERE id = candidate.id
        AND design_brief = candidate.design_brief;
      IF FOUND THEN
        corrected_count := corrected_count + 1;
      END IF;
    END IF;
  END LOOP;

  RAISE NOTICE 'design_brief envelopes corrected: %', corrected_count;
END
$migration$;

-- ---------------------------------------------------------------------------
-- 20260925014000_c7f2e2d1-702d-4830-b298-513b6599fe88.sql
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.jsonb_object_length(jsonb);

-- ---------------------------------------------------------------------------
-- 20260927213255_2b89ebce-802b-484e-a5b7-7d9000e1c8a2.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.project_templates ADD COLUMN IF NOT EXISTS blueprint jsonb, ADD COLUMN IF NOT EXISTS source_client_id uuid REFERENCES public.clients(id), ADD COLUMN IF NOT EXISTS archived_at timestamptz;
CREATE INDEX IF NOT EXISTS project_templates_brand_archive_idx ON public.project_templates(brand_id, archived_at);
DROP POLICY IF EXISTS "project_templates read visible" ON public.project_templates;
CREATE POLICY "project_templates read visible" ON public.project_templates FOR SELECT TO authenticated USING (is_system OR (brand_id IS NOT NULL AND public.is_brand_member(brand_id,auth.uid()) AND (source_client_id IS NULL OR public.can_access_client(source_client_id,auth.uid()))));
DROP POLICY IF EXISTS "project_templates insert brand" ON public.project_templates;
CREATE POLICY "project_templates insert brand" ON public.project_templates FOR INSERT TO authenticated WITH CHECK (NOT is_system AND brand_id IS NOT NULL AND public.is_brand_member(brand_id,auth.uid()) AND (source_client_id IS NULL OR (EXISTS (SELECT 1 FROM public.clients c WHERE c.id=source_client_id AND c.brand_id=project_templates.brand_id) AND public.can_access_client(source_client_id,auth.uid()))));
DROP POLICY IF EXISTS "project_templates update brand" ON public.project_templates;
CREATE POLICY "project_templates update brand" ON public.project_templates FOR UPDATE TO authenticated USING (NOT is_system AND brand_id IS NOT NULL AND public.is_brand_member(brand_id,auth.uid()) AND (source_client_id IS NULL OR public.can_access_client(source_client_id,auth.uid()))) WITH CHECK (NOT is_system AND brand_id IS NOT NULL AND public.is_brand_member(brand_id,auth.uid()) AND (source_client_id IS NULL OR (EXISTS (SELECT 1 FROM public.clients c WHERE c.id=source_client_id AND c.brand_id=project_templates.brand_id) AND public.can_access_client(source_client_id,auth.uid()))));
DROP POLICY IF EXISTS "project_templates delete brand" ON public.project_templates;
CREATE POLICY "project_templates delete brand" ON public.project_templates FOR DELETE TO authenticated USING (NOT is_system AND brand_id IS NOT NULL AND public.is_brand_member(brand_id,auth.uid()) AND (source_client_id IS NULL OR public.can_access_client(source_client_id,auth.uid())));
CREATE OR REPLACE FUNCTION public.save_project_template(_brand_id uuid, _template_id uuid, _name text, _description text, _blueprint jsonb, _source_project_id uuid DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE _uid uuid:=auth.uid(); _id uuid; _client uuid; _job jsonb; _task jsonb; _item jsonb; _row record; _role text; _count int:=0;
BEGIN
 IF _uid IS NULL OR NOT public.is_brand_member(_brand_id,_uid) THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;
 _role:=public.app_access_role(_uid,_brand_id);
 IF _role NOT IN ('super_admin','admin','manager','user') THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;
 IF length(trim(coalesce(_name,''))) NOT BETWEEN 2 AND 120 OR jsonb_typeof(_blueprint) <> 'object' OR jsonb_typeof(_blueprint->'jobs') <> 'array' OR jsonb_typeof(_blueprint->'participants') <> 'array' OR jsonb_typeof(_blueprint->'texts') <> 'array' THEN RAISE EXCEPTION 'Invalid template'; END IF;
 IF jsonb_array_length(_blueprint->'jobs') > 100 OR jsonb_array_length(_blueprint->'texts') > 300 OR jsonb_array_length(_blueprint->'participants') > 100 OR length(_blueprint::text)>500000 THEN RAISE EXCEPTION 'Template too large'; END IF;
 IF _source_project_id IS NOT NULL THEN
  SELECT p.client_id INTO _client FROM public.projects p WHERE p.id=_source_project_id AND p.brand_id=_brand_id AND public.can_access_project(p.id,_uid);
  IF NOT FOUND THEN RAISE EXCEPTION 'Project out of scope' USING ERRCODE='42501'; END IF;
 ELSIF _role NOT IN ('super_admin','admin') THEN RAISE EXCEPTION 'Workspace template requires admin'; END IF;
 IF _template_id IS NOT NULL THEN
  SELECT t.id INTO _id FROM public.project_templates t WHERE t.id=_template_id AND t.brand_id=_brand_id AND NOT t.is_system AND t.archived_at IS NULL AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,_uid)) FOR UPDATE;
  IF _id IS NULL THEN RAISE EXCEPTION 'Template unavailable' USING ERRCODE='42501'; END IF;
 END IF;
 FOR _job IN SELECT value FROM jsonb_array_elements(_blueprint->'jobs') LOOP
  IF length(trim(coalesce(_job->>'name',''))) NOT BETWEEN 1 AND 120 OR jsonb_typeof(_job->'tasks') <> 'array' OR jsonb_array_length(_job->'tasks') > 300 THEN RAISE EXCEPTION 'Invalid job'; END IF;
  IF _job->>'assigneeId' IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.brand_members bm WHERE bm.user_id=(_job->>'assigneeId')::uuid AND bm.brand_id=_brand_id AND bm.is_active) THEN RAISE EXCEPTION 'Invalid assignee'; END IF;
  FOR _task IN SELECT value FROM jsonb_array_elements(_job->'tasks') LOOP
   _count:=_count+1;
   IF _count>1000 OR length(trim(coalesce(_task->>'title',''))) NOT BETWEEN 1 AND 200 OR coalesce(_task->>'priority','medium') NOT IN ('low','medium','high','urgent') OR coalesce((_task->>'estimatedMinutes')::int,0)<0 THEN RAISE EXCEPTION 'Invalid task'; END IF;
   IF _task->>'assigneeId' IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.brand_members bm WHERE bm.user_id=(_task->>'assigneeId')::uuid AND bm.brand_id=_brand_id AND bm.is_active) THEN RAISE EXCEPTION 'Invalid assignee'; END IF;
  END LOOP;
 END LOOP;
 FOREACH _item IN ARRAY ARRAY(SELECT value FROM jsonb_array_elements(_blueprint->'participants')) LOOP
  IF NOT EXISTS(SELECT 1 FROM public.brand_members bm WHERE bm.user_id=trim(both '"' from _item::text)::uuid AND bm.brand_id=_brand_id AND bm.is_active) THEN RAISE EXCEPTION 'Invalid participant'; END IF;
 END LOOP;
 FOR _item IN SELECT value FROM jsonb_array_elements(_blueprint->'texts') LOOP
  IF (_item->>'level') NOT IN ('project','job','task') OR (_item->>'kind') NOT IN ('description','comment') OR length(coalesce(_item->>'body','')) NOT BETWEEN 1 AND 4000 THEN RAISE EXCEPTION 'Invalid text'; END IF;
 END LOOP;
 IF _blueprint->>'ownerId' IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.brand_members bm WHERE bm.user_id=(_blueprint->>'ownerId')::uuid AND bm.brand_id=_brand_id AND bm.is_active) THEN RAISE EXCEPTION 'Invalid owner'; END IF;
 IF _id IS NULL THEN INSERT INTO public.project_templates(brand_id,name,description,created_by,source_client_id,blueprint) VALUES(_brand_id,trim(_name),_description,_uid,_client,_blueprint) RETURNING id INTO _id;
 ELSE UPDATE public.project_templates SET name=trim(_name),description=_description,source_client_id=_client,blueprint=_blueprint WHERE id=_id; END IF;
 RETURN _id;
END $$;
REVOKE ALL ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) TO authenticated;
CREATE OR REPLACE FUNCTION public.instantiate_project_template(_template_id uuid,_brand_id uuid,_client_id uuid,_project_name text) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE _uid uuid:=auth.uid(); _new uuid; _t public.project_templates%ROWTYPE; _job jsonb; _task jsonb; _text jsonb; _job_id uuid; _task_id uuid; _job_ids uuid[]:=ARRAY[]::uuid[]; _task_ids uuid[]:=ARRAY[]::uuid[]; _j int:=0; _k int; _assignee uuid; _person text; _owner uuid; _role text; _legacy record; _legacy_task record;
BEGIN
 IF _uid IS NULL OR NOT public.is_brand_member(_brand_id,_uid) THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;
 _role:=public.app_access_role(_uid,_brand_id);
 IF _role NOT IN ('super_admin','admin','manager','user') THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;
 IF length(trim(coalesce(_project_name,''))) NOT BETWEEN 2 AND 120 THEN RAISE EXCEPTION 'Invalid project name'; END IF;
 IF _client_id IS NULL THEN IF _role NOT IN ('super_admin','admin') THEN RAISE EXCEPTION 'Client required' USING ERRCODE='42501'; END IF;
 ELSIF NOT EXISTS(SELECT 1 FROM public.clients WHERE id=_client_id AND brand_id=_brand_id) OR NOT public.can_access_client(_client_id,_uid) THEN RAISE EXCEPTION 'Client out of scope' USING ERRCODE='42501'; END IF;
 SELECT * INTO _t FROM public.project_templates WHERE id=_template_id AND (is_system OR (brand_id=_brand_id AND (source_client_id IS NULL OR public.can_access_client(source_client_id,_uid)))) AND archived_at IS NULL;
 IF NOT FOUND THEN RAISE EXCEPTION 'Template unavailable' USING ERRCODE='42501'; END IF;
 IF _t.source_client_id IS NOT NULL AND _t.source_client_id IS DISTINCT FROM _client_id THEN RAISE EXCEPTION 'Source client restriction' USING ERRCODE='42501'; END IF;
 IF _t.blueprint IS NOT NULL THEN
  _owner:=nullif(_t.blueprint->>'ownerId','')::uuid;
  IF _owner IS NOT NULL AND (_client_id IS NULL AND _role NOT IN ('super_admin','admin') OR _client_id IS NOT NULL AND NOT public.can_access_client(_client_id,_owner)) THEN _owner:=NULL; END IF;
 END IF;
 INSERT INTO public.projects(brand_id,client_id,name,description,status,owner_id) VALUES(_brand_id,_client_id,trim(_project_name),CASE WHEN _t.blueprint IS NOT NULL THEN _t.blueprint->>'description' ELSE NULL END,'active',coalesce(_owner,_uid)) RETURNING id INTO _new;
 IF _t.blueprint IS NULL THEN
  FOR _legacy IN SELECT * FROM public.project_template_jobs WHERE template_id=_template_id ORDER BY position,id LOOP
   INSERT INTO public.project_jobs(project_id,brand_id,name,description,color,position) VALUES(_new,_brand_id,_legacy.name,_legacy.description,_legacy.color,_legacy.position) RETURNING id INTO _job_id;
   FOR _legacy_task IN SELECT * FROM public.project_template_tasks WHERE template_job_id=_legacy.id ORDER BY position,id LOOP
    INSERT INTO public.tasks(brand_id,client_id,project_id,job_id,title,description,priority,estimated_minutes,position,status,created_by) VALUES(_brand_id,_client_id,_new,_job_id,_legacy_task.title,_legacy_task.description,coalesce(_legacy_task.priority,'medium')::public.task_priority,_legacy_task.estimated_minutes,_legacy_task.position,'todo',_uid);
   END LOOP;
  END LOOP;
 ELSE
  FOR _job IN SELECT value FROM jsonb_array_elements(_t.blueprint->'jobs') LOOP
   _j:=_j+1; _k:=0; _assignee:=nullif(_job->>'assigneeId','')::uuid;
   IF _assignee IS NOT NULL AND _client_id IS NOT NULL AND NOT public.can_access_client(_client_id,_assignee) THEN _assignee:=NULL; END IF;
   INSERT INTO public.project_jobs(project_id,brand_id,name,description,color,position,assignee_id,estimated_minutes) VALUES(_new,_brand_id,_job->>'name',_job->>'description',_job->>'color',_j-1,_assignee,nullif(_job->>'estimatedMinutes','')::int) RETURNING id INTO _job_id;
   _job_ids:=array_append(_job_ids,_job_id);
   FOR _task IN SELECT value FROM jsonb_array_elements(_job->'tasks') LOOP
    _k:=_k+1; _assignee:=nullif(_task->>'assigneeId','')::uuid;
    IF _assignee IS NOT NULL AND _client_id IS NOT NULL AND NOT public.can_access_client(_client_id,_assignee) THEN _assignee:=NULL; END IF;
    INSERT INTO public.tasks(brand_id,client_id,project_id,job_id,title,description,priority,estimated_minutes,position,status,created_by,assignee_id) VALUES(_brand_id,_client_id,_new,_job_id,_task->>'title',_task->>'description',coalesce(_task->>'priority','medium')::public.task_priority,nullif(_task->>'estimatedMinutes','')::int,_k-1,'todo',_uid,_assignee) RETURNING id INTO _task_id;
    _task_ids:=array_append(_task_ids,_task_id);
   END LOOP;
  END LOOP;
  FOR _person IN SELECT jsonb_array_elements_text(_t.blueprint->'participants') LOOP
   IF _client_id IS NULL OR public.can_access_client(_client_id,_person::uuid) THEN INSERT INTO public.project_participants(brand_id,project_id,user_id) VALUES(_brand_id,_new,_person::uuid) ON CONFLICT DO NOTHING; END IF;
  END LOOP;
  FOR _text IN SELECT value FROM jsonb_array_elements(_t.blueprint->'texts') LOOP
   IF _text->>'kind'='description' THEN CONTINUE; END IF;
   IF _text->>'level'='project' THEN INSERT INTO public.work_comments(brand_id,project_id,author_id,body,mentions) VALUES(_brand_id,_new,_uid,_text->>'body','{}');
   ELSIF _text->>'level'='job' AND coalesce((_text->>'jobIndex')::int,-1)+1 BETWEEN 1 AND array_length(_job_ids,1) THEN INSERT INTO public.work_comments(brand_id,project_id,job_id,author_id,body,mentions) VALUES(_brand_id,_new,_job_ids[(_text->>'jobIndex')::int+1],_uid,_text->>'body','{}');
   ELSIF _text->>'level'='task' AND coalesce((_text->>'taskIndex')::int,-1)+1 BETWEEN 1 AND array_length(_task_ids,1) THEN INSERT INTO public.task_comments(brand_id,task_id,author_id,body,mentions) VALUES(_brand_id,_task_ids[(_text->>'taskIndex')::int+1],_uid,_text->>'body','{}'); END IF;
  END LOOP;
 END IF;
 RETURN _new;
END $$;
REVOKE ALL ON FUNCTION public.instantiate_project_template(uuid,uuid,uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.instantiate_project_template(uuid,uuid,uuid,text) TO authenticated;

-- ---------------------------------------------------------------------------
-- 20260927213432_cff431ff-d3bc-4042-a176-e18fe6f77886.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) SECURITY INVOKER;

-- ---------------------------------------------------------------------------
-- 20260927213607_94ec3792-4157-434f-8a70-bbae3649a098.sql
-- ---------------------------------------------------------------------------
DROP POLICY IF EXISTS "templates read" ON public.project_templates; DROP POLICY IF EXISTS "templates write" ON public.project_templates; DROP POLICY IF EXISTS "template_jobs read" ON public.project_template_jobs; DROP POLICY IF EXISTS "template_jobs write" ON public.project_template_jobs; DROP POLICY IF EXISTS "template_tasks read" ON public.project_template_tasks; DROP POLICY IF EXISTS "template_tasks write" ON public.project_template_tasks;
CREATE POLICY "template_jobs read" ON public.project_template_jobs FOR SELECT TO authenticated USING (EXISTS(SELECT 1 FROM public.project_templates t WHERE t.id=template_id AND (t.is_system OR (t.brand_id IS NOT NULL AND public.is_brand_member(t.brand_id,auth.uid()) AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid()))))));
CREATE POLICY "template_jobs write" ON public.project_template_jobs FOR ALL TO authenticated USING (EXISTS(SELECT 1 FROM public.project_templates t WHERE t.id=template_id AND NOT t.is_system AND t.brand_id IS NOT NULL AND public.is_brand_member(t.brand_id,auth.uid()) AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid())))) WITH CHECK (EXISTS(SELECT 1 FROM public.project_templates t WHERE t.id=template_id AND NOT t.is_system AND t.brand_id IS NOT NULL AND public.is_brand_member(t.brand_id,auth.uid()) AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid()))));
CREATE POLICY "template_tasks read" ON public.project_template_tasks FOR SELECT TO authenticated USING (EXISTS(SELECT 1 FROM public.project_template_jobs j JOIN public.project_templates t ON t.id=j.template_id WHERE j.id=template_job_id AND (t.is_system OR (t.brand_id IS NOT NULL AND public.is_brand_member(t.brand_id,auth.uid()) AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid()))))));
CREATE POLICY "template_tasks write" ON public.project_template_tasks FOR ALL TO authenticated USING (EXISTS(SELECT 1 FROM public.project_template_jobs j JOIN public.project_templates t ON t.id=j.template_id WHERE j.id=template_job_id AND NOT t.is_system AND t.brand_id IS NOT NULL AND public.is_brand_member(t.brand_id,auth.uid()) AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid())))) WITH CHECK (EXISTS(SELECT 1 FROM public.project_template_jobs j JOIN public.project_templates t ON t.id=j.template_id WHERE j.id=template_job_id AND NOT t.is_system AND t.brand_id IS NOT NULL AND public.is_brand_member(t.brand_id,auth.uid()) AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid()))));
REVOKE EXECUTE ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) FROM authenticated;

-- ---------------------------------------------------------------------------
-- 20260927234855_1e7f249c-bfd6-495d-9008-f82ce76eab9d.sql
-- ---------------------------------------------------------------------------
CREATE TABLE public.project_duplication_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  source_project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  created_by uuid NOT NULL,
  request_id uuid NOT NULL,
  duplicated_project_id uuid REFERENCES public.projects(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (created_by, request_id)
);
GRANT SELECT, INSERT ON public.project_duplication_requests TO authenticated;
GRANT ALL ON public.project_duplication_requests TO service_role;
ALTER TABLE public.project_duplication_requests ENABLE ROW LEVEL SECURITY;
CREATE POLICY "duplication requests own read" ON public.project_duplication_requests FOR SELECT TO authenticated USING (created_by=auth.uid() AND public.can_access_project(source_project_id,auth.uid()));
CREATE POLICY "duplication requests own insert" ON public.project_duplication_requests FOR INSERT TO authenticated WITH CHECK (created_by=auth.uid() AND public.can_access_project(source_project_id,auth.uid()));
CREATE INDEX project_duplication_requests_source_idx ON public.project_duplication_requests(source_project_id,created_at DESC);

CREATE OR REPLACE FUNCTION public.duplicate_project(_project_id uuid,_brand_id uuid,_request_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE
 _uid uuid:=auth.uid(); _source public.projects%ROWTYPE; _new uuid; _existing uuid; _owner uuid;
 _job record; _task record; _new_job uuid; _new_task uuid; _person record;
BEGIN
 IF _uid IS NULL OR _request_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated' USING ERRCODE='42501'; END IF;
 SELECT * INTO _source FROM public.projects WHERE id=_project_id AND brand_id=_brand_id;
 IF NOT FOUND OR NOT public.can_access_project(_project_id,_uid) THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;

 INSERT INTO public.project_duplication_requests(brand_id,source_project_id,created_by,request_id)
 VALUES(_brand_id,_project_id,_uid,_request_id)
 ON CONFLICT(created_by,request_id) DO NOTHING;
 SELECT duplicated_project_id INTO _existing FROM public.project_duplication_requests WHERE created_by=_uid AND request_id=_request_id FOR UPDATE;
 IF _existing IS NOT NULL THEN RETURN _existing; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.project_duplication_requests WHERE created_by=_uid AND request_id=_request_id AND source_project_id=_project_id AND brand_id=_brand_id) THEN RAISE EXCEPTION 'Request conflict' USING ERRCODE='23505'; END IF;

 _owner:=_source.owner_id;
 IF _owner IS NOT NULL AND _source.client_id IS NOT NULL AND NOT public.can_access_client(_source.client_id,_owner) THEN _owner:=NULL; END IF;
 INSERT INTO public.projects(brand_id,client_id,name,description,status,status_id,color,progress,start_date,due_at,goals,owner_id,done_at,archived_at,monthly_plan_id)
 VALUES(_source.brand_id,_source.client_id,'COPIA - '||_source.name,_source.description,'active',NULL,_source.color,0,_source.start_date,_source.due_at,_source.goals,coalesce(_owner,_uid),NULL,NULL,NULL)
 RETURNING id INTO _new;

 FOR _person IN SELECT pp.user_id FROM public.project_participants pp WHERE pp.project_id=_project_id ORDER BY pp.created_at LOOP
  IF _source.client_id IS NULL OR public.can_access_client(_source.client_id,_person.user_id) THEN
   INSERT INTO public.project_participants(brand_id,project_id,user_id) VALUES(_brand_id,_new,_person.user_id) ON CONFLICT DO NOTHING;
  END IF;
 END LOOP;

 FOR _job IN SELECT * FROM public.project_jobs WHERE project_id=_project_id AND brand_id=_brand_id AND archived_at IS NULL ORDER BY position,created_at,id LOOP
  IF _job.assignee_id IS NOT NULL AND _source.client_id IS NOT NULL AND NOT public.can_access_client(_source.client_id,_job.assignee_id) THEN _job.assignee_id:=NULL; END IF;
  INSERT INTO public.project_jobs(project_id,brand_id,name,description,color,position,assignee_id,start_date,due_at,status_id,estimated_minutes,done_at,archived_at)
  VALUES(_new,_brand_id,_job.name,_job.description,_job.color,_job.position,_job.assignee_id,_job.start_date,_job.due_at,NULL,_job.estimated_minutes,NULL,NULL) RETURNING id INTO _new_job;
  FOR _task IN SELECT * FROM public.tasks WHERE job_id=_job.id AND brand_id=_brand_id AND archived_at IS NULL ORDER BY position,created_at,id LOOP
   IF _task.assignee_id IS NOT NULL AND _source.client_id IS NOT NULL AND NOT public.can_access_client(_source.client_id,_task.assignee_id) THEN _task.assignee_id:=NULL; END IF;
   INSERT INTO public.tasks(brand_id,client_id,project_id,job_id,title,description,status,priority,assignee_id,due_at,start_date,status_id,done,done_at,archived_at,estimated_minutes,total_minutes,position,created_by,post_id)
   VALUES(_brand_id,_source.client_id,_new,_new_job,_task.title,_task.description,'todo',_task.priority,_task.assignee_id,_task.due_at,_task.start_date,NULL,false,NULL,NULL,_task.estimated_minutes,0,_task.position,_uid,NULL) RETURNING id INTO _new_task;
   INSERT INTO public.task_subtasks(brand_id,task_id,title,done,position,created_by)
   SELECT _brand_id,_new_task,s.title,false,s.position,_uid FROM public.task_subtasks s WHERE s.task_id=_task.id ORDER BY s.position,s.created_at,s.id;
  END LOOP;
 END LOOP;
 UPDATE public.project_duplication_requests SET duplicated_project_id=_new WHERE created_by=_uid AND request_id=_request_id;
 RETURN _new;
END $$;
REVOKE ALL ON FUNCTION public.duplicate_project(uuid,uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.duplicate_project(uuid,uuid,uuid) TO authenticated,service_role;

-- ---------------------------------------------------------------------------
-- 20260927235549_94cb8fc3-4e40-4d10-b055-2c5a707f66e2.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.duplicate_project(uuid,uuid,uuid) SECURITY INVOKER;
GRANT UPDATE (duplicated_project_id) ON public.project_duplication_requests TO authenticated;
CREATE POLICY "duplication requests own completion" ON public.project_duplication_requests FOR UPDATE TO authenticated USING (created_by=auth.uid() AND public.can_access_project(source_project_id,auth.uid())) WITH CHECK (created_by=auth.uid() AND public.can_access_project(source_project_id,auth.uid()));

-- ---------------------------------------------------------------------------
-- 20260928000039_c9977e06-9284-421c-8337-b96fd926f18f.sql
-- ---------------------------------------------------------------------------
REVOKE INSERT ON public.project_duplication_requests FROM authenticated;
GRANT INSERT (brand_id, source_project_id, created_by, request_id) ON public.project_duplication_requests TO authenticated;
DROP POLICY "duplication requests own insert" ON public.project_duplication_requests;
CREATE POLICY "duplication requests own insert" ON public.project_duplication_requests FOR INSERT TO authenticated WITH CHECK (created_by=auth.uid() AND duplicated_project_id IS NULL AND public.can_access_project(source_project_id,auth.uid()) AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=source_project_id AND p.brand_id=project_duplication_requests.brand_id AND public.is_agency_operator(auth.uid(),project_duplication_requests.brand_id)));
DROP POLICY "duplication requests own completion" ON public.project_duplication_requests;
CREATE POLICY "duplication requests own completion" ON public.project_duplication_requests FOR UPDATE TO authenticated USING (created_by=auth.uid() AND duplicated_project_id IS NULL AND public.can_access_project(source_project_id,auth.uid())) WITH CHECK (created_by=auth.uid() AND duplicated_project_id IS NOT NULL AND public.can_access_project(source_project_id,auth.uid()) AND EXISTS (SELECT 1 FROM public.projects source JOIN public.projects copied ON copied.id=project_duplication_requests.duplicated_project_id WHERE source.id=project_duplication_requests.source_project_id AND source.brand_id=project_duplication_requests.brand_id AND copied.brand_id=project_duplication_requests.brand_id AND copied.client_id IS NOT DISTINCT FROM source.client_id AND public.can_access_project(copied.id,auth.uid())));

-- ---------------------------------------------------------------------------
-- 20260928000313_3df01d3d-4b2b-423b-8b47-6a7706eae8af.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.duplicate_project(_project_id uuid,_brand_id uuid,_request_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $$
DECLARE
 _uid uuid:=auth.uid(); _source public.projects%ROWTYPE; _new uuid; _existing uuid; _owner uuid;
 _job record; _task record; _new_job uuid; _new_task uuid; _person record;
BEGIN
 IF _uid IS NULL OR _request_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated' USING ERRCODE='42501'; END IF;
 SELECT * INTO _source FROM public.projects WHERE id=_project_id AND brand_id=_brand_id;
 IF NOT FOUND OR NOT public.can_access_project(_project_id,_uid) OR NOT public.is_agency_operator(_uid,_brand_id) THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;
 INSERT INTO public.project_duplication_requests(brand_id,source_project_id,created_by,request_id) VALUES(_brand_id,_project_id,_uid,_request_id) ON CONFLICT(created_by,request_id) DO NOTHING;
 SELECT duplicated_project_id INTO _existing FROM public.project_duplication_requests WHERE created_by=_uid AND request_id=_request_id FOR UPDATE;
 IF _existing IS NOT NULL THEN RETURN _existing; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.project_duplication_requests WHERE created_by=_uid AND request_id=_request_id AND source_project_id=_project_id AND brand_id=_brand_id) THEN RAISE EXCEPTION 'Request conflict' USING ERRCODE='23505'; END IF;
 _owner:=_source.owner_id;
 IF _owner IS NOT NULL AND _source.client_id IS NOT NULL AND NOT public.can_access_client(_source.client_id,_owner) THEN _owner:=NULL; END IF;
 INSERT INTO public.projects(brand_id,client_id,name,description,status,status_id,color,progress,start_date,due_at,goals,owner_id,done_at,archived_at,monthly_plan_id)
 VALUES(_source.brand_id,_source.client_id,'COPIA - '||_source.name,_source.description,'active',NULL,_source.color,0,_source.start_date,_source.due_at,_source.goals,coalesce(_owner,_uid),NULL,NULL,NULL) RETURNING id INTO _new;
 FOR _person IN SELECT pp.user_id FROM public.project_participants pp WHERE pp.project_id=_project_id ORDER BY pp.created_at LOOP
  IF _source.client_id IS NULL OR public.can_access_client(_source.client_id,_person.user_id) THEN
   INSERT INTO public.project_participants(brand_id,project_id,user_id) VALUES(_brand_id,_new,_person.user_id) ON CONFLICT DO NOTHING;
  END IF;
 END LOOP;
 FOR _job IN SELECT * FROM public.project_jobs WHERE project_id=_project_id AND brand_id=_brand_id AND archived_at IS NULL ORDER BY position,created_at,id LOOP
  IF _job.assignee_id IS NOT NULL AND _source.client_id IS NOT NULL AND NOT public.can_access_client(_source.client_id,_job.assignee_id) THEN _job.assignee_id:=NULL; END IF;
  INSERT INTO public.project_jobs(project_id,brand_id,name,description,color,position,assignee_id,start_date,due_at,status_id,estimated_minutes,done_at,archived_at)
  VALUES(_new,_brand_id,_job.name,_job.description,_job.color,_job.position,_job.assignee_id,_job.start_date,_job.due_at,NULL,_job.estimated_minutes,NULL,NULL) RETURNING id INTO _new_job;
  FOR _task IN SELECT * FROM public.tasks WHERE job_id=_job.id AND project_id=_project_id AND brand_id=_brand_id AND archived_at IS NULL ORDER BY position,created_at,id LOOP
   IF _task.assignee_id IS NOT NULL AND _source.client_id IS NOT NULL AND NOT public.can_access_client(_source.client_id,_task.assignee_id) THEN _task.assignee_id:=NULL; END IF;
   INSERT INTO public.tasks(brand_id,client_id,project_id,job_id,title,description,status,priority,assignee_id,due_at,start_date,status_id,done,done_at,archived_at,estimated_minutes,total_minutes,position,created_by,post_id)
   VALUES(_brand_id,_source.client_id,_new,_new_job,_task.title,_task.description,'todo',_task.priority,_task.assignee_id,_task.due_at,_task.start_date,NULL,false,NULL,NULL,_task.estimated_minutes,0,_task.position,_uid,NULL) RETURNING id INTO _new_task;
   INSERT INTO public.task_subtasks(brand_id,task_id,title,done,position,created_by)
   SELECT _brand_id,_new_task,s.title,false,s.position,_uid FROM public.task_subtasks s WHERE s.task_id=_task.id ORDER BY s.position,s.created_at,s.id;
  END LOOP;
 END LOOP;
 FOR _task IN SELECT * FROM public.tasks WHERE project_id=_project_id AND job_id IS NULL AND brand_id=_brand_id AND archived_at IS NULL ORDER BY position,created_at,id LOOP
  IF _task.assignee_id IS NOT NULL AND _source.client_id IS NOT NULL AND NOT public.can_access_client(_source.client_id,_task.assignee_id) THEN _task.assignee_id:=NULL; END IF;
  INSERT INTO public.tasks(brand_id,client_id,project_id,job_id,title,description,status,priority,assignee_id,due_at,start_date,status_id,done,done_at,archived_at,estimated_minutes,total_minutes,position,created_by,post_id)
  VALUES(_brand_id,_source.client_id,_new,NULL,_task.title,_task.description,'todo',_task.priority,_task.assignee_id,_task.due_at,_task.start_date,NULL,false,NULL,NULL,_task.estimated_minutes,0,_task.position,_uid,NULL) RETURNING id INTO _new_task;
  INSERT INTO public.task_subtasks(brand_id,task_id,title,done,position,created_by)
  SELECT _brand_id,_new_task,s.title,false,s.position,_uid FROM public.task_subtasks s WHERE s.task_id=_task.id ORDER BY s.position,s.created_at,s.id;
 END LOOP;
 UPDATE public.project_duplication_requests SET duplicated_project_id=_new WHERE created_by=_uid AND request_id=_request_id;
 RETURN _new;
END $$;

-- ---------------------------------------------------------------------------
-- 20260928000945_54133f19-7bcd-46a5-a721-e0b40ee42d7e.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.duplicate_project(_project_id uuid,_brand_id uuid,_request_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $$
DECLARE
  _uid uuid:=auth.uid(); _source public.projects%ROWTYPE; _new uuid; _existing uuid; _owner uuid;
  _job record; _task record; _new_job uuid; _new_task uuid; _person record;
BEGIN
  IF _uid IS NULL OR _request_id IS NULL THEN RAISE EXCEPTION 'Unauthenticated' USING ERRCODE='42501'; END IF;
  SELECT * INTO _source FROM public.projects WHERE id=_project_id AND brand_id=_brand_id;
  IF NOT FOUND OR NOT public.can_access_project(_project_id,_uid) OR NOT public.is_agency_operator(_uid,_brand_id) THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;
  INSERT INTO public.project_duplication_requests(brand_id,source_project_id,created_by,request_id) VALUES(_brand_id,_project_id,_uid,_request_id) ON CONFLICT(created_by,request_id) DO NOTHING;
  SELECT duplicated_project_id INTO _existing FROM public.project_duplication_requests WHERE created_by=_uid AND request_id=_request_id FOR UPDATE;
  IF NOT EXISTS(SELECT 1 FROM public.project_duplication_requests WHERE created_by=_uid AND request_id=_request_id AND source_project_id=_project_id AND brand_id=_brand_id) THEN RAISE EXCEPTION 'Request conflict' USING ERRCODE='23505'; END IF;
  IF _existing IS NOT NULL THEN RETURN _existing; END IF;
  _owner:=_source.owner_id;
  IF _owner IS NOT NULL AND _source.client_id IS NOT NULL AND NOT public.can_access_client(_source.client_id,_owner) THEN _owner:=NULL; END IF;
  INSERT INTO public.projects(brand_id,client_id,name,description,status,status_id,color,progress,start_date,due_at,goals,owner_id,done_at,archived_at,monthly_plan_id)
  VALUES(_source.brand_id,_source.client_id,'COPIA - '||_source.name,_source.description,'active',NULL,_source.color,0,_source.start_date,_source.due_at,_source.goals,coalesce(_owner,_uid),NULL,NULL,NULL) RETURNING id INTO _new;
  FOR _person IN SELECT pp.user_id FROM public.project_participants pp WHERE pp.project_id=_project_id ORDER BY pp.created_at LOOP
    IF _source.client_id IS NULL OR public.can_access_client(_source.client_id,_person.user_id) THEN INSERT INTO public.project_participants(brand_id,project_id,user_id) VALUES(_brand_id,_new,_person.user_id) ON CONFLICT DO NOTHING; END IF;
  END LOOP;
  FOR _job IN SELECT * FROM public.project_jobs WHERE project_id=_project_id AND brand_id=_brand_id AND archived_at IS NULL ORDER BY position,created_at,id LOOP
    IF _job.assignee_id IS NOT NULL AND _source.client_id IS NOT NULL AND NOT public.can_access_client(_source.client_id,_job.assignee_id) THEN _job.assignee_id:=NULL; END IF;
    INSERT INTO public.project_jobs(project_id,brand_id,name,description,color,position,assignee_id,start_date,due_at,status_id,estimated_minutes,done_at,archived_at)
    VALUES(_new,_brand_id,_job.name,_job.description,_job.color,_job.position,_job.assignee_id,_job.start_date,_job.due_at,NULL,_job.estimated_minutes,NULL,NULL) RETURNING id INTO _new_job;
    FOR _task IN SELECT * FROM public.tasks WHERE job_id=_job.id AND project_id=_project_id AND brand_id=_brand_id AND archived_at IS NULL ORDER BY position,created_at,id LOOP
      IF _task.assignee_id IS NOT NULL AND _source.client_id IS NOT NULL AND NOT public.can_access_client(_source.client_id,_task.assignee_id) THEN _task.assignee_id:=NULL; END IF;
      INSERT INTO public.tasks(brand_id,client_id,project_id,job_id,title,description,status,priority,assignee_id,due_at,start_date,status_id,done,done_at,archived_at,estimated_minutes,total_minutes,position,created_by,post_id)
      VALUES(_brand_id,_source.client_id,_new,_new_job,_task.title,_task.description,'todo',_task.priority,_task.assignee_id,_task.due_at,_task.start_date,NULL,false,NULL,NULL,_task.estimated_minutes,0,_task.position,_uid,NULL) RETURNING id INTO _new_task;
      INSERT INTO public.task_subtasks(brand_id,task_id,title,done,position,created_by)
      SELECT _brand_id,_new_task,s.title,false,s.position,_uid FROM public.task_subtasks s WHERE s.task_id=_task.id ORDER BY s.position,s.created_at,s.id;
    END LOOP;
  END LOOP;
  FOR _task IN SELECT * FROM public.tasks WHERE project_id=_project_id AND job_id IS NULL AND brand_id=_brand_id AND archived_at IS NULL ORDER BY position,created_at,id LOOP
    IF _task.assignee_id IS NOT NULL AND _source.client_id IS NOT NULL AND NOT public.can_access_client(_source.client_id,_task.assignee_id) THEN _task.assignee_id:=NULL; END IF;
    INSERT INTO public.tasks(brand_id,client_id,project_id,job_id,title,description,status,priority,assignee_id,due_at,start_date,status_id,done,done_at,archived_at,estimated_minutes,total_minutes,position,created_by,post_id)
    VALUES(_brand_id,_source.client_id,_new,NULL,_task.title,_task.description,'todo',_task.priority,_task.assignee_id,_task.due_at,_task.start_date,NULL,false,NULL,NULL,_task.estimated_minutes,0,_task.position,_uid,NULL) RETURNING id INTO _new_task;
    INSERT INTO public.task_subtasks(brand_id,task_id,title,done,position,created_by)
    SELECT _brand_id,_new_task,s.title,false,s.position,_uid FROM public.task_subtasks s WHERE s.task_id=_task.id ORDER BY s.position,s.created_at,s.id;
  END LOOP;
  UPDATE public.project_duplication_requests SET duplicated_project_id=_new WHERE created_by=_uid AND request_id=_request_id;
  RETURN _new;
END $$;
REVOKE ALL ON FUNCTION public.duplicate_project(uuid,uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.duplicate_project(uuid,uuid,uuid) TO authenticated,service_role;

-- ---------------------------------------------------------------------------
-- 20260928001357_5a6d4165-bbb1-4327-9640-66aafbc4468f.sql
-- ---------------------------------------------------------------------------
GRANT EXECUTE ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) TO authenticated; REVOKE INSERT, UPDATE, DELETE ON public.project_templates FROM authenticated; REVOKE INSERT, UPDATE, DELETE ON public.project_template_jobs FROM authenticated; REVOKE INSERT, UPDATE, DELETE ON public.project_template_tasks FROM authenticated;

-- ---------------------------------------------------------------------------
-- 20260928001508_28e2757c-1c76-49ad-9538-2b74791edc1f.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) SECURITY DEFINER; REVOKE ALL ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- 20260928001601_69c197d1-991f-488d-a154-26d5b2621875.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) SECURITY INVOKER; GRANT SELECT, INSERT, UPDATE ON public.project_templates TO authenticated; GRANT SELECT ON public.project_template_jobs, public.project_template_tasks TO authenticated; REVOKE DELETE ON public.project_templates, public.project_template_jobs, public.project_template_tasks FROM authenticated;

-- ---------------------------------------------------------------------------
-- 20260928002104_464e2467-53f4-4fb7-b097-3e668ad5e240.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) SECURITY DEFINER;
REVOKE ALL ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) TO authenticated;
CREATE OR REPLACE FUNCTION public.archive_project_template(_brand_id uuid, _template_id uuid)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE _uid uuid := auth.uid(); _id uuid;
BEGIN
 IF _uid IS NULL OR NOT public.is_brand_member(_brand_id,_uid) OR public.app_access_role(_uid,_brand_id) NOT IN ('super_admin','admin','manager','user') THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;
 UPDATE public.project_templates t SET archived_at=now() WHERE t.id=_template_id AND t.brand_id=_brand_id AND NOT t.is_system AND t.archived_at IS NULL AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,_uid)) RETURNING t.id INTO _id;
 IF _id IS NULL THEN RAISE EXCEPTION 'Template unavailable' USING ERRCODE='42501'; END IF;
 RETURN _id;
END $$;
REVOKE ALL ON FUNCTION public.archive_project_template(uuid,uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.archive_project_template(uuid,uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- 20260928002648_0dda744a-d14e-4ef6-af8d-f1a82675905e.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) SECURITY INVOKER;
ALTER FUNCTION public.archive_project_template(uuid,uuid) SECURITY INVOKER;
GRANT SELECT, INSERT, UPDATE ON public.project_templates TO authenticated;
GRANT SELECT ON public.project_template_jobs, public.project_template_tasks TO authenticated;
REVOKE DELETE ON public.project_templates FROM authenticated;
DROP POLICY IF EXISTS "project_templates insert brand" ON public.project_templates;
CREATE POLICY "project_templates insert brand" ON public.project_templates FOR INSERT TO authenticated WITH CHECK (NOT is_system AND brand_id IS NOT NULL AND public.is_brand_member(brand_id,auth.uid()) AND public.app_access_role(auth.uid(),brand_id) IN ('super_admin','admin','manager','user') AND (source_client_id IS NULL AND public.app_access_role(auth.uid(),brand_id) IN ('super_admin','admin') OR source_client_id IS NOT NULL AND EXISTS (SELECT 1 FROM public.clients c WHERE c.id=source_client_id AND c.brand_id=project_templates.brand_id) AND public.can_access_client(source_client_id,auth.uid())));
DROP POLICY IF EXISTS "project_templates update brand" ON public.project_templates;
CREATE POLICY "project_templates update brand" ON public.project_templates FOR UPDATE TO authenticated USING (NOT is_system AND brand_id IS NOT NULL AND public.is_brand_member(brand_id,auth.uid()) AND public.app_access_role(auth.uid(),brand_id) IN ('super_admin','admin','manager','user') AND (source_client_id IS NULL OR public.can_access_client(source_client_id,auth.uid()))) WITH CHECK (NOT is_system AND brand_id IS NOT NULL AND public.is_brand_member(brand_id,auth.uid()) AND public.app_access_role(auth.uid(),brand_id) IN ('super_admin','admin','manager','user') AND (source_client_id IS NULL AND public.app_access_role(auth.uid(),brand_id) IN ('super_admin','admin') OR source_client_id IS NOT NULL AND EXISTS (SELECT 1 FROM public.clients c WHERE c.id=source_client_id AND c.brand_id=project_templates.brand_id) AND public.can_access_client(source_client_id,auth.uid())));

-- ---------------------------------------------------------------------------
-- 20260928003648_0215a428-74fc-455f-8508-b6d38511dadb.sql
-- ---------------------------------------------------------------------------
CREATE TABLE public.project_template_requests (
  id uuid PRIMARY KEY,
  brand_id uuid NOT NULL REFERENCES public.brands(id),
  template_id uuid NOT NULL REFERENCES public.project_templates(id),
  client_id uuid REFERENCES public.clients(id),
  project_name text NOT NULL,
  created_by uuid NOT NULL,
  project_id uuid REFERENCES public.projects(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE ON public.project_template_requests TO authenticated;
GRANT ALL ON public.project_template_requests TO service_role;
ALTER TABLE public.project_template_requests ENABLE ROW LEVEL SECURITY;
CREATE POLICY "template requests own read" ON public.project_template_requests FOR SELECT TO authenticated USING (created_by=auth.uid() AND public.is_brand_member(brand_id,auth.uid()));
CREATE POLICY "template requests own insert" ON public.project_template_requests FOR INSERT TO authenticated WITH CHECK (created_by=auth.uid() AND project_id IS NULL AND public.is_brand_member(brand_id,auth.uid()) AND (client_id IS NULL OR public.can_access_client(client_id,auth.uid())));
CREATE POLICY "template requests own update" ON public.project_template_requests FOR UPDATE TO authenticated USING (created_by=auth.uid() AND public.is_brand_member(brand_id,auth.uid())) WITH CHECK (created_by=auth.uid() AND public.is_brand_member(brand_id,auth.uid()) AND (client_id IS NULL OR public.can_access_client(client_id,auth.uid())));
CREATE OR REPLACE FUNCTION public.instantiate_project_template_once(_template_id uuid,_brand_id uuid,_client_id uuid,_project_name text,_request_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $$
DECLARE _uid uuid:=auth.uid(); _existing public.project_template_requests%ROWTYPE; _new uuid; _normalized text:=trim(_project_name);
BEGIN
 IF _uid IS NULL OR _request_id IS NULL OR NOT public.is_brand_member(_brand_id,_uid) THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;
 IF length(_normalized) NOT BETWEEN 2 AND 120 THEN RAISE EXCEPTION 'Invalid project name'; END IF;
 IF _client_id IS NOT NULL AND NOT public.can_access_client(_client_id,_uid) THEN RAISE EXCEPTION 'Client out of scope' USING ERRCODE='42501'; END IF;
 SELECT * INTO _existing FROM public.project_template_requests WHERE id=_request_id FOR UPDATE;
 IF FOUND THEN
  IF _existing.created_by IS DISTINCT FROM _uid OR _existing.template_id IS DISTINCT FROM _template_id OR _existing.brand_id IS DISTINCT FROM _brand_id OR _existing.client_id IS DISTINCT FROM _client_id OR _existing.project_name IS DISTINCT FROM _normalized THEN RAISE EXCEPTION 'Request already used for another project' USING ERRCODE='23505'; END IF;
  IF _existing.project_id IS NOT NULL THEN RETURN _existing.project_id; END IF;
 ELSE
  INSERT INTO public.project_template_requests(id,brand_id,template_id,client_id,project_name,created_by) VALUES(_request_id,_brand_id,_template_id,_client_id,_normalized,_uid);
 END IF;
 _new:=public.instantiate_project_template(_template_id,_brand_id,_client_id,_normalized);
 UPDATE public.project_template_requests SET project_id=_new,updated_at=now() WHERE id=_request_id AND created_by=_uid;
 RETURN _new;
END $$;
REVOKE ALL ON FUNCTION public.instantiate_project_template_once(uuid,uuid,uuid,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.instantiate_project_template_once(uuid,uuid,uuid,text,uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- 20260928004009_b6e88af8-c54a-458d-a1d0-8937acd02f8c.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) RENAME TO save_project_template_checked_base;
REVOKE ALL ON FUNCTION public.save_project_template_checked_base(uuid,uuid,text,text,jsonb,uuid) FROM PUBLIC,anon,authenticated;
CREATE FUNCTION public.save_project_template(_brand_id uuid,_template_id uuid,_name text,_description text,_blueprint jsonb,_source_project_id uuid DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $fn$
DECLARE _text jsonb; _source uuid; _kind text; _client uuid; _uid uuid:=auth.uid();
BEGIN
 IF _uid IS NULL THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;
 IF _source_project_id IS NOT NULL THEN
  SELECT p.client_id INTO _client FROM public.projects p WHERE p.id=_source_project_id AND p.brand_id=_brand_id AND public.can_access_project(p.id,_uid);
  IF NOT FOUND THEN RAISE EXCEPTION 'Project out of scope' USING ERRCODE='42501'; END IF;
  FOR _text IN SELECT value FROM jsonb_array_elements(coalesce(_blueprint->'texts','[]'::jsonb)) LOOP
   _source:=nullif(_text->>'sourceId','')::uuid; _kind:=_text->>'sourceKind';
   IF _source IS NULL OR NOT (
    (_kind='work_comment' AND EXISTS (SELECT 1 FROM public.work_comments c WHERE c.id=_source AND c.project_id=_source_project_id AND c.brand_id=_brand_id)) OR
    (_kind='task_comment' AND EXISTS (SELECT 1 FROM public.task_comments c JOIN public.tasks t ON t.id=c.task_id WHERE c.id=_source AND t.project_id=_source_project_id AND c.brand_id=_brand_id AND public.can_access_task(t.id,_uid))) OR
    (_kind='client_briefing' AND EXISTS (SELECT 1 FROM public.client_briefings b WHERE b.id=_source AND b.client_id=_client AND public.can_access_client(b.client_id,_uid))) OR
    (_kind='brand_briefing' AND EXISTS (SELECT 1 FROM public.brand_briefings b WHERE b.id=_source AND b.client_id=_client AND b.brand_id=_brand_id AND public.can_access_client(b.client_id,_uid)))
   ) THEN RAISE EXCEPTION 'Source text out of scope' USING ERRCODE='42501'; END IF;
  END LOOP;
 END IF;
 RETURN public.save_project_template_checked_base(_brand_id,_template_id,_name,_description,_blueprint,_source_project_id);
END $fn$;
REVOKE ALL ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- 20260928004126_a3b8f3f4-41df-4cff-9f55-86c8916f0e7c.sql
-- ---------------------------------------------------------------------------
DO $migration$
DECLARE _definition text; _old text; _new text;
BEGIN
 _definition:=pg_get_functiondef('public.instantiate_project_template(uuid,uuid,uuid,text)'::regprocedure);
 _old:=substring(_definition from 'FOR _text IN SELECT value FROM jsonb_array_elements\(_t\.blueprint -> ''texts''\) LOOP[\s\S]*?END LOOP;');
 IF _old IS NULL THEN _old:=substring(_definition from 'FOR _text IN SELECT value FROM jsonb_array_elements\(_t\.blueprint->''texts''\) LOOP[\s\S]*?END LOOP;'); END IF;
 IF _old IS NULL THEN RAISE EXCEPTION 'Expected template text loop not found'; END IF;
 _new:=$body$FOR _text IN SELECT value FROM jsonb_array_elements(_t.blueprint->'texts') LOOP
    IF length(trim(coalesce(_text->>'body',''))) = 0 THEN CONTINUE; END IF;
    IF _text->>'level'='project' THEN
      UPDATE public.projects SET description=concat_ws(E'\n\n',nullif(description,''),_text->>'body') WHERE id=_new;
    ELSIF _text->>'level'='job' AND coalesce((_text->>'jobIndex')::int,-1)+1 BETWEEN 1 AND coalesce(array_length(_job_ids,1),0) THEN
      UPDATE public.project_jobs SET description=concat_ws(E'\n\n',nullif(description,''),_text->>'body') WHERE id=_job_ids[(_text->>'jobIndex')::int+1];
    ELSIF _text->>'level'='task' AND coalesce((_text->>'taskIndex')::int,-1)+1 BETWEEN 1 AND coalesce(array_length(_task_ids,1),0) THEN
      UPDATE public.tasks SET description=concat_ws(E'\n\n',nullif(description,''),_text->>'body') WHERE id=_task_ids[(_text->>'taskIndex')::int+1];
    END IF;
   END LOOP;$body$;
 EXECUTE replace(_definition,_old,_new);
END $migration$;

-- ---------------------------------------------------------------------------
-- 20260928004244_06276abe-ae00-452e-919c-b7c1f1cece4e.sql
-- ---------------------------------------------------------------------------
DO $migration$
DECLARE _definition text; _anchor text; _addition text;
BEGIN
 _definition:=pg_get_functiondef('public.instantiate_project_template(uuid,uuid,uuid,text)'::regprocedure);
 _anchor:='FOR _person IN SELECT jsonb_array_elements_text(_t.blueprint -> ''participants'') LOOP';
 IF position(_anchor in _definition)=0 THEN _anchor:='FOR _person IN SELECT jsonb_array_elements_text(_t.blueprint->''participants'') LOOP'; END IF;
 IF position(_anchor in _definition)=0 THEN RAISE EXCEPTION 'Expected participants loop not found'; END IF;
 _addition:=$body$FOR _task IN SELECT value FROM jsonb_array_elements(coalesce(_t.blueprint->'directTasks','[]'::jsonb)) LOOP
    _k:=_k+1; _assignee:=nullif(_task->>'assigneeId','')::uuid;
    IF _assignee IS NOT NULL AND _client_id IS NOT NULL AND NOT public.can_access_client(_client_id,_assignee) THEN _assignee:=NULL; END IF;
    INSERT INTO public.tasks(brand_id,client_id,project_id,job_id,title,description,priority,estimated_minutes,position,status,created_by,assignee_id)
    VALUES(_brand_id,_client_id,_new,NULL,_task->>'title',_task->>'description',coalesce(_task->>'priority','medium')::public.task_priority,nullif(_task->>'estimatedMinutes','')::int,_k-1,'todo',_uid,_assignee) RETURNING id INTO _task_id;
    _task_ids:=array_append(_task_ids,_task_id);
   END LOOP;
   $body$;
 EXECUTE replace(_definition,_anchor,_addition || _anchor);
END $migration$;

-- ---------------------------------------------------------------------------
-- 20260928004322_7707cf99-e209-4147-a370-cbf5f9663684.sql
-- ---------------------------------------------------------------------------
DO $migration$
DECLARE _definition text; _guard text;
BEGIN
 _definition:=pg_get_functiondef('public.save_project_template_checked_base(uuid,uuid,text,text,jsonb,uuid)'::regprocedure);
 IF position('BEGIN' in _definition)=0 THEN RAISE EXCEPTION 'Expected function body'; END IF;
 _guard:=$body$
 IF _source_project_id IS NOT NULL THEN
  FOR _item IN SELECT value FROM jsonb_array_elements(coalesce(_blueprint->'texts','[]'::jsonb)) LOOP
   IF _item ? 'sourceId' THEN
    IF NOT (
     ((_item->>'sourceKind')='work_comment' AND EXISTS (SELECT 1 FROM public.work_comments c WHERE c.id=(_item->>'sourceId')::uuid AND c.project_id=_source_project_id AND c.brand_id=_brand_id)) OR
     ((_item->>'sourceKind')='task_comment' AND EXISTS (SELECT 1 FROM public.task_comments c JOIN public.tasks t ON t.id=c.task_id WHERE c.id=(_item->>'sourceId')::uuid AND t.project_id=_source_project_id AND c.brand_id=_brand_id AND public.can_access_task(t.id,_uid))) OR
     ((_item->>'sourceKind')='client_briefing' AND EXISTS (SELECT 1 FROM public.client_briefings b JOIN public.projects p ON p.client_id=b.client_id WHERE b.id=(_item->>'sourceId')::uuid AND p.id=_source_project_id AND public.can_access_client(b.client_id,_uid))) OR
     ((_item->>'sourceKind')='brand_briefing' AND EXISTS (SELECT 1 FROM public.brand_briefings b JOIN public.projects p ON p.client_id=b.client_id WHERE b.id=(_item->>'sourceId')::uuid AND p.id=_source_project_id AND b.brand_id=_brand_id AND public.can_access_client(b.client_id,_uid)))
    ) THEN RAISE EXCEPTION 'Source text out of scope' USING ERRCODE='42501'; END IF;
   END IF;
  END LOOP;
 END IF;
 $body$;
 _definition:=replace(_definition,'BEGIN', 'BEGIN' || _guard);
 EXECUTE replace(_definition,'save_project_template_checked_base','save_project_template');
END $migration$;
DROP FUNCTION public.save_project_template_checked_base(uuid,uuid,text,text,jsonb,uuid);
REVOKE ALL ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- 20260928004526_cde4840a-3895-40b2-acc6-c7689e46fccf.sql
-- ---------------------------------------------------------------------------
REVOKE INSERT, UPDATE ON public.project_template_requests FROM authenticated;
DROP POLICY IF EXISTS "template requests own insert" ON public.project_template_requests;
DROP POLICY IF EXISTS "template requests own update" ON public.project_template_requests;
ALTER FUNCTION public.instantiate_project_template_once(uuid,uuid,uuid,text,uuid) SECURITY DEFINER;
REVOKE ALL ON FUNCTION public.instantiate_project_template_once(uuid,uuid,uuid,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.instantiate_project_template_once(uuid,uuid,uuid,text,uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- 20260928004649_5a9beab8-4348-4437-b7ec-55716bc2620d.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.instantiate_project_template_once(uuid,uuid,uuid,text,uuid) SECURITY INVOKER;
GRANT INSERT ON public.project_template_requests TO authenticated;
CREATE POLICY "template requests own completed insert" ON public.project_template_requests FOR INSERT TO authenticated WITH CHECK (created_by=auth.uid() AND project_id IS NOT NULL AND public.is_brand_member(brand_id,auth.uid()) AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.brand_id=project_template_requests.brand_id AND p.client_id IS NOT DISTINCT FROM project_template_requests.client_id AND p.name=project_name AND p.owner_id=auth.uid() AND public.can_access_project(p.id,auth.uid())));
CREATE OR REPLACE FUNCTION public.instantiate_project_template_once(_template_id uuid,_brand_id uuid,_client_id uuid,_project_name text,_request_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $fn$
DECLARE _uid uuid:=auth.uid(); _existing public.project_template_requests%ROWTYPE; _new uuid; _normalized text:=trim(_project_name);
BEGIN
 IF _uid IS NULL OR _request_id IS NULL OR NOT public.is_brand_member(_brand_id,_uid) THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;
 IF length(_normalized) NOT BETWEEN 2 AND 120 THEN RAISE EXCEPTION 'Invalid project name'; END IF;
 IF _client_id IS NOT NULL AND NOT public.can_access_client(_client_id,_uid) THEN RAISE EXCEPTION 'Client out of scope' USING ERRCODE='42501'; END IF;
 SELECT * INTO _existing FROM public.project_template_requests WHERE id=_request_id;
 IF FOUND THEN
  IF _existing.created_by IS DISTINCT FROM _uid OR _existing.template_id IS DISTINCT FROM _template_id OR _existing.brand_id IS DISTINCT FROM _brand_id OR _existing.client_id IS DISTINCT FROM _client_id OR _existing.project_name IS DISTINCT FROM _normalized THEN RAISE EXCEPTION 'Request already used for another project' USING ERRCODE='23505'; END IF;
  IF _existing.project_id IS NOT NULL THEN RETURN _existing.project_id; END IF;
 END IF;
 _new:=public.instantiate_project_template(_template_id,_brand_id,_client_id,_normalized);
 INSERT INTO public.project_template_requests(id,brand_id,template_id,client_id,project_name,created_by,project_id) VALUES(_request_id,_brand_id,_template_id,_client_id,_normalized,_uid,_new);
 RETURN _new;
END $fn$;
REVOKE ALL ON FUNCTION public.instantiate_project_template_once(uuid,uuid,uuid,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.instantiate_project_template_once(uuid,uuid,uuid,text,uuid) TO authenticated;

-- ---------------------------------------------------------------------------
-- 20260928005017_ab27812d-f011-46da-ba3c-6474bc1399de.sql
-- ---------------------------------------------------------------------------
DROP POLICY IF EXISTS "template requests own completed insert" ON public.project_template_requests;
CREATE POLICY "template requests own completed insert" ON public.project_template_requests FOR INSERT TO authenticated WITH CHECK (created_by=auth.uid() AND project_id IS NOT NULL AND public.is_brand_member(brand_id,auth.uid()) AND EXISTS (SELECT 1 FROM public.projects p WHERE p.id=project_id AND p.brand_id=project_template_requests.brand_id AND p.client_id IS NOT DISTINCT FROM project_template_requests.client_id AND p.name=project_name AND public.can_access_project(p.id,auth.uid())));
DO $migration$
DECLARE _definition text;
BEGIN
 _definition:=pg_get_functiondef('public.instantiate_project_template(uuid,uuid,uuid,text)'::regprocedure);
 IF position('FOR _task IN SELECT value FROM jsonb_array_elements(coalesce(_t.blueprint->''directTasks'',''[]''::jsonb)) LOOP' in _definition)=0 THEN RAISE EXCEPTION 'Direct task loop not found'; END IF;
 _definition:=replace(_definition,'FOR _task IN SELECT value FROM jsonb_array_elements(coalesce(_t.blueprint->''directTasks'',''[]''::jsonb)) LOOP','_k:=0;' || chr(10) || '   FOR _task IN SELECT value FROM jsonb_array_elements(coalesce(_t.blueprint->''directTasks'',''[]''::jsonb)) LOOP');
 EXECUTE _definition;
END $migration$;
DO $migration$
DECLARE _definition text;
BEGIN
 _definition:=pg_get_functiondef('public.save_project_template(uuid,uuid,text,text,jsonb,uuid)'::regprocedure);
 _definition:=replace(_definition,'IF _item ? ''sourceId'' THEN','IF (_item->>''kind'')=''comment'' AND (NOT (_item ? ''sourceId'') OR NOT (_item ? ''sourceKind'')) THEN RAISE EXCEPTION ''Missing source text proof'' USING ERRCODE=''42501''; END IF;' || chr(10) || '   IF _item ? ''sourceId'' THEN');
 EXECUTE _definition;
END $migration$;

-- ---------------------------------------------------------------------------
-- 20260928013316_2818f617-12f0-4957-aeef-5330cf7a7f18.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.can_manage_project_templates(_brand_id uuid, _user_id uuid DEFAULT auth.uid()) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $fn$ SELECT _brand_id IS NOT NULL AND _user_id IS NOT NULL AND (public.is_super_admin(_user_id) OR (public.is_brand_member(_brand_id,_user_id) AND public.app_access_role(_user_id,_brand_id)='admin')) $fn$;
REVOKE ALL ON FUNCTION public.can_manage_project_templates(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.can_manage_project_templates(uuid,uuid) TO authenticated;
DROP POLICY IF EXISTS "project_templates insert brand" ON public.project_templates;
CREATE POLICY "project_templates insert brand" ON public.project_templates FOR INSERT TO authenticated WITH CHECK (NOT is_system AND brand_id IS NOT NULL AND public.can_manage_project_templates(brand_id,auth.uid()) AND (source_client_id IS NULL OR (EXISTS (SELECT 1 FROM public.clients c WHERE c.id=source_client_id AND c.brand_id=project_templates.brand_id) AND public.can_access_client(source_client_id,auth.uid()))));
DROP POLICY IF EXISTS "project_templates update brand" ON public.project_templates;
CREATE POLICY "project_templates update brand" ON public.project_templates FOR UPDATE TO authenticated USING (NOT is_system AND brand_id IS NOT NULL AND public.can_manage_project_templates(brand_id,auth.uid()) AND (source_client_id IS NULL OR public.can_access_client(source_client_id,auth.uid()))) WITH CHECK (NOT is_system AND brand_id IS NOT NULL AND public.can_manage_project_templates(brand_id,auth.uid()) AND (source_client_id IS NULL OR (EXISTS (SELECT 1 FROM public.clients c WHERE c.id=source_client_id AND c.brand_id=project_templates.brand_id) AND public.can_access_client(source_client_id,auth.uid()))));
DROP POLICY IF EXISTS "project_templates delete brand" ON public.project_templates;
CREATE POLICY "project_templates delete brand" ON public.project_templates FOR DELETE TO authenticated USING (NOT is_system AND brand_id IS NOT NULL AND public.can_manage_project_templates(brand_id,auth.uid()) AND (source_client_id IS NULL OR public.can_access_client(source_client_id,auth.uid())));
DROP POLICY IF EXISTS "template_jobs write" ON public.project_template_jobs;
CREATE POLICY "template_jobs write" ON public.project_template_jobs FOR ALL TO authenticated USING (EXISTS (SELECT 1 FROM public.project_templates t WHERE t.id=project_template_jobs.template_id AND NOT t.is_system AND public.can_manage_project_templates(t.brand_id,auth.uid()) AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid())))) WITH CHECK (EXISTS (SELECT 1 FROM public.project_templates t WHERE t.id=project_template_jobs.template_id AND NOT t.is_system AND public.can_manage_project_templates(t.brand_id,auth.uid()) AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid()))));
DROP POLICY IF EXISTS "template_tasks write" ON public.project_template_tasks;
CREATE POLICY "template_tasks write" ON public.project_template_tasks FOR ALL TO authenticated USING (EXISTS (SELECT 1 FROM public.project_template_jobs j JOIN public.project_templates t ON t.id=j.template_id WHERE j.id=project_template_tasks.template_job_id AND NOT t.is_system AND public.can_manage_project_templates(t.brand_id,auth.uid()) AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid())))) WITH CHECK (EXISTS (SELECT 1 FROM public.project_template_jobs j JOIN public.project_templates t ON t.id=j.template_id WHERE j.id=project_template_tasks.template_job_id AND NOT t.is_system AND public.can_manage_project_templates(t.brand_id,auth.uid()) AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid()))));
GRANT DELETE ON public.project_templates TO authenticated;
REVOKE INSERT, UPDATE, DELETE ON public.project_template_jobs,public.project_template_tasks FROM authenticated;
CREATE OR REPLACE FUNCTION public.save_project_template(_brand_id uuid,_template_id uuid,_name text,_description text,_blueprint jsonb,_source_project_id uuid DEFAULT NULL) RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $fn$
DECLARE _uid uuid:=auth.uid(); _id uuid; _client uuid; _job jsonb; _task jsonb; _item jsonb; _role text; _count int:=0;
BEGIN
 IF NOT public.can_manage_project_templates(_brand_id,_uid) THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF;
 IF length(trim(coalesce(_name,''))) NOT BETWEEN 2 AND 120 OR jsonb_typeof(_blueprint)<>'object' OR jsonb_typeof(_blueprint->'jobs')<>'array' OR jsonb_typeof(_blueprint->'participants')<>'array' OR jsonb_typeof(_blueprint->'texts')<>'array' THEN RAISE EXCEPTION 'Invalid template'; END IF;
 IF jsonb_array_length(_blueprint->'jobs')>100 OR jsonb_array_length(_blueprint->'texts')>300 OR jsonb_array_length(_blueprint->'participants')>100 OR length(_blueprint::text)>500000 THEN RAISE EXCEPTION 'Template too large'; END IF;
 IF _source_project_id IS NOT NULL THEN
  SELECT p.client_id INTO _client FROM public.projects p WHERE p.id=_source_project_id AND p.brand_id=_brand_id AND public.can_access_project(p.id,_uid);
  IF NOT FOUND THEN RAISE EXCEPTION 'Project out of scope' USING ERRCODE='42501'; END IF;
 END IF;
 FOR _item IN SELECT value FROM jsonb_array_elements(_blueprint->'texts') LOOP
  IF (_item->>'level') NOT IN ('project','job','task') OR (_item->>'kind') NOT IN ('description','comment') OR length(coalesce(_item->>'body','')) NOT BETWEEN 1 AND 4000 THEN RAISE EXCEPTION 'Invalid text'; END IF;
  IF (_item->>'kind')='comment' AND _source_project_id IS NOT NULL AND (NOT (_item ? 'sourceId') OR NOT (_item ? 'sourceKind')) THEN RAISE EXCEPTION 'Missing source text proof' USING ERRCODE='42501'; END IF;
  IF _item ? 'sourceId' THEN
   IF _source_project_id IS NULL OR NOT (
    ((_item->>'sourceKind')='work_comment' AND EXISTS (SELECT 1 FROM public.work_comments c WHERE c.id=(_item->>'sourceId')::uuid AND c.project_id=_source_project_id AND c.brand_id=_brand_id AND public.can_access_project(c.project_id,_uid))) OR
    ((_item->>'sourceKind')='task_comment' AND EXISTS (SELECT 1 FROM public.task_comments c JOIN public.tasks t ON t.id=c.task_id WHERE c.id=(_item->>'sourceId')::uuid AND t.project_id=_source_project_id AND c.brand_id=_brand_id AND public.can_access_task(t.id,_uid))) OR
    ((_item->>'sourceKind')='client_briefing' AND EXISTS (SELECT 1 FROM public.client_briefings b JOIN public.projects p ON p.client_id=b.client_id WHERE b.id=(_item->>'sourceId')::uuid AND p.id=_source_project_id AND p.brand_id=_brand_id AND public.can_access_client(b.client_id,_uid))) OR
    ((_item->>'sourceKind')='brand_briefing' AND EXISTS (SELECT 1 FROM public.brand_briefings b JOIN public.projects p ON p.client_id=b.client_id WHERE b.id=(_item->>'sourceId')::uuid AND p.id=_source_project_id AND p.brand_id=_brand_id AND b.brand_id=_brand_id AND public.can_access_client(b.client_id,_uid)))
   ) THEN RAISE EXCEPTION 'Source text out of scope' USING ERRCODE='42501'; END IF;
  END IF;
 END LOOP;
 IF _template_id IS NOT NULL THEN
  SELECT t.id INTO _id FROM public.project_templates t WHERE t.id=_template_id AND t.brand_id=_brand_id AND NOT t.is_system AND t.archived_at IS NULL AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,_uid)) FOR UPDATE;
  IF _id IS NULL THEN RAISE EXCEPTION 'Template unavailable' USING ERRCODE='42501'; END IF;
 END IF;
 FOR _job IN SELECT value FROM jsonb_array_elements(_blueprint->'jobs') LOOP
  IF length(trim(coalesce(_job->>'name',''))) NOT BETWEEN 1 AND 120 OR jsonb_typeof(_job->'tasks')<>'array' OR jsonb_array_length(_job->'tasks')>300 THEN RAISE EXCEPTION 'Invalid job'; END IF;
  IF _job->>'assigneeId' IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.brand_members bm WHERE bm.user_id=(_job->>'assigneeId')::uuid AND bm.brand_id=_brand_id AND bm.is_active) THEN RAISE EXCEPTION 'Invalid assignee'; END IF;
  FOR _task IN SELECT value FROM jsonb_array_elements(_job->'tasks') LOOP
   _count:=_count+1;
   IF _count>1000 OR length(trim(coalesce(_task->>'title',''))) NOT BETWEEN 1 AND 200 OR coalesce(_task->>'priority','medium') NOT IN ('low','medium','high','urgent') OR coalesce((_task->>'estimatedMinutes')::int,0)<0 THEN RAISE EXCEPTION 'Invalid task'; END IF;
   IF _task->>'assigneeId' IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.brand_members bm WHERE bm.user_id=(_task->>'assigneeId')::uuid AND bm.brand_id=_brand_id AND bm.is_active) THEN RAISE EXCEPTION 'Invalid assignee'; END IF;
  END LOOP;
 END LOOP;
 FOR _item IN SELECT value FROM jsonb_array_elements(_blueprint->'participants') LOOP
  IF NOT EXISTS(SELECT 1 FROM public.brand_members bm WHERE bm.user_id=trim(both '"' from _item::text)::uuid AND bm.brand_id=_brand_id AND bm.is_active) THEN RAISE EXCEPTION 'Invalid participant'; END IF;
 END LOOP;
 IF _blueprint->>'ownerId' IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.brand_members bm WHERE bm.user_id=(_blueprint->>'ownerId')::uuid AND bm.brand_id=_brand_id AND bm.is_active) THEN RAISE EXCEPTION 'Invalid owner'; END IF;
 IF _id IS NULL THEN INSERT INTO public.project_templates(brand_id,name,description,created_by,source_client_id,blueprint) VALUES(_brand_id,trim(_name),_description,_uid,_client,_blueprint) RETURNING id INTO _id;
 ELSE UPDATE public.project_templates SET name=trim(_name),description=_description,source_client_id=_client,blueprint=_blueprint WHERE id=_id; END IF;
 RETURN _id;
END $fn$;
REVOKE ALL ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.save_project_template(uuid,uuid,text,text,jsonb,uuid) TO authenticated;
CREATE OR REPLACE FUNCTION public.archive_project_template(_brand_id uuid,_template_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $fn$ DECLARE _id uuid; BEGIN IF NOT public.can_manage_project_templates(_brand_id,auth.uid()) THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF; UPDATE public.project_templates t SET archived_at=now() WHERE t.id=_template_id AND t.brand_id=_brand_id AND NOT t.is_system AND t.archived_at IS NULL AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid())) RETURNING t.id INTO _id; IF _id IS NULL THEN RAISE EXCEPTION 'Template unavailable' USING ERRCODE='42501'; END IF; RETURN _id; END $fn$;
REVOKE ALL ON FUNCTION public.archive_project_template(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.archive_project_template(uuid,uuid) TO authenticated;
CREATE FUNCTION public.restore_project_template(_brand_id uuid,_template_id uuid) RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $fn$ DECLARE _id uuid; BEGIN IF NOT public.can_manage_project_templates(_brand_id,auth.uid()) THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF; UPDATE public.project_templates t SET archived_at=NULL WHERE t.id=_template_id AND t.brand_id=_brand_id AND NOT t.is_system AND t.archived_at IS NOT NULL AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid())) RETURNING t.id INTO _id; IF _id IS NULL THEN RAISE EXCEPTION 'Template unavailable' USING ERRCODE='42501'; END IF; RETURN _id; END $fn$;
REVOKE ALL ON FUNCTION public.restore_project_template(uuid,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.restore_project_template(uuid,uuid) TO authenticated;
CREATE FUNCTION public.delete_project_template(_brand_id uuid,_template_id uuid,_confirmation text) RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $fn$ DECLARE _model public.project_templates%ROWTYPE; BEGIN IF NOT public.can_manage_project_templates(_brand_id,auth.uid()) THEN RAISE EXCEPTION 'Forbidden' USING ERRCODE='42501'; END IF; SELECT * INTO _model FROM public.project_templates t WHERE t.id=_template_id AND t.brand_id=_brand_id AND NOT t.is_system AND (t.source_client_id IS NULL OR public.can_access_client(t.source_client_id,auth.uid())) FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'Template unavailable' USING ERRCODE='42501'; END IF; IF _confirmation IS DISTINCT FROM _model.name THEN RAISE EXCEPTION 'Confirmation does not match model name' USING ERRCODE='22023'; END IF; IF EXISTS(SELECT 1 FROM public.project_template_requests r WHERE r.template_id=_template_id) THEN RAISE EXCEPTION 'Model has creation records; archive instead' USING ERRCODE='23503'; END IF; DELETE FROM public.project_templates t WHERE t.id=_template_id AND t.brand_id=_brand_id; RETURN _template_id; END $fn$;
REVOKE ALL ON FUNCTION public.delete_project_template(uuid,uuid,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.delete_project_template(uuid,uuid,text) TO authenticated;

-- ---------------------------------------------------------------------------
-- 20260928013437_f05b1686-ee2e-4b5c-ac0f-fc03fa43db82.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.can_manage_project_templates(uuid,uuid) SECURITY INVOKER;

-- ---------------------------------------------------------------------------
-- 20260928013858_903164d8-e054-42f2-a15a-1bb51815a2d2.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.can_manage_project_templates(_brand_id uuid,_user_id uuid DEFAULT auth.uid()) RETURNS boolean LANGUAGE sql STABLE SECURITY INVOKER SET search_path=public AS $fn$ SELECT _brand_id IS NOT NULL AND auth.uid() IS NOT NULL AND _user_id=auth.uid() AND (public.is_super_admin(auth.uid()) OR (public.is_brand_member(_brand_id,auth.uid()) AND public.app_access_role(auth.uid(),_brand_id)='admin')) $fn$;
DROP POLICY IF EXISTS "project_templates read visible" ON public.project_templates;
CREATE POLICY "project_templates read visible" ON public.project_templates FOR SELECT TO authenticated USING (is_system OR (brand_id IS NOT NULL AND public.is_brand_member(brand_id,auth.uid()) AND (archived_at IS NULL OR public.can_manage_project_templates(brand_id,auth.uid())) AND (source_client_id IS NULL OR public.can_access_client(source_client_id,auth.uid()))));

-- ---------------------------------------------------------------------------
-- 20260928020655_d1e488d6-5fae-4b14-a247-721b6047a57b.sql
-- ---------------------------------------------------------------------------
-- Revoga somente capacidades administrativas herdadas pelo papel anônimo nas duas tabelas de controle criadas após o endurecimento de privilégios.
-- Não altera grants de authenticated/service_role, RLS, dados nem os registros da operação.
REVOKE MAINTAIN, TRUNCATE, TRIGGER, REFERENCES ON TABLE public.project_duplication_requests FROM anon;
REVOKE MAINTAIN, TRUNCATE, TRIGGER, REFERENCES ON TABLE public.project_template_requests FROM anon;

-- ---------------------------------------------------------------------------
-- 20261001192055_07806172-0af1-4fc6-8ccf-39d16572547d.sql
-- ---------------------------------------------------------------------------
UPDATE public.brand_connections AS bc
SET text_fallback_provider = CASE
  WHEN coalesce(bc.providers -> 'groq' ->> 'connected', 'false') = 'true'
   AND EXISTS (
     SELECT 1
     FROM public.brand_api_credentials AS credential
     WHERE credential.brand_id = bc.brand_id
       AND credential.provider = 'groq'
   )
  THEN 'groq'
  ELSE NULL
END;

UPDATE public.brand_connections AS bc
SET text_provider = coalesce(
  (
    SELECT candidate.provider
    FROM unnest(ARRAY['openai', 'anthropic', 'gemini']) WITH ORDINALITY AS candidate(provider, ord)
    WHERE coalesce(bc.providers -> candidate.provider ->> 'connected', 'false') = 'true'
      AND EXISTS (
        SELECT 1
        FROM public.brand_api_credentials AS credential
        WHERE credential.brand_id = bc.brand_id
          AND credential.provider = candidate.provider
      )
    ORDER BY candidate.ord
    LIMIT 1
  ),
  'openai'
)
WHERE bc.text_provider NOT IN ('openai', 'anthropic', 'gemini');

ALTER TABLE public.brand_connections
  DROP CONSTRAINT IF EXISTS brand_connections_text_provider_check,
  DROP CONSTRAINT IF EXISTS brand_connections_text_fallback_provider_check;

ALTER TABLE public.brand_connections
  ADD CONSTRAINT brand_connections_text_provider_check
    CHECK (text_provider IN ('openai', 'anthropic', 'gemini')),
  ADD CONSTRAINT brand_connections_text_fallback_provider_check
    CHECK (text_fallback_provider IS NULL OR text_fallback_provider = 'groq');

-- ---------------------------------------------------------------------------
-- 20261001201627_fe2a1cfc-566a-494c-8044-a24c6ac7451b.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.ai_model_health
  ADD COLUMN IF NOT EXISTS brand_id uuid REFERENCES public.brands(id) ON DELETE CASCADE;

CREATE INDEX IF NOT EXISTS ai_model_health_brand_provider_checked_idx
  ON public.ai_model_health (brand_id, provider, checked_at DESC);

ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS ai_run_id uuid;

CREATE INDEX IF NOT EXISTS posts_ai_phase_run_idx
  ON public.posts (ai_phase, ai_phase_at)
  WHERE deleted_at IS NULL AND ai_phase = 'copy_running';

CREATE OR REPLACE FUNCTION public.post_copy_queue_has_work()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.posts p
    WHERE p.deleted_at IS NULL
      AND coalesce(p.copy, '') = ''
      AND coalesce(p.ai_phase, 'idea') IN (
        'idea', 'copy_failed', 'copy_failed_retryable', 'copy_running'
      )
  );
$$;

REVOKE ALL ON FUNCTION public.post_copy_queue_has_work() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_copy_queue_has_work() TO service_role;

CREATE OR REPLACE FUNCTION public.post_copy_queue_drain_off()
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF public.post_copy_queue_has_work() THEN
    PERFORM public.post_copy_queue_drain_on();
    RETURN false;
  END IF;

  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron')
     AND EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'post-content-drain') THEN
    PERFORM cron.unschedule('post-content-drain');
  END IF;
  UPDATE public.post_copy_queue_state SET drain_scheduled = false WHERE id;
  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.post_copy_queue_drain_off() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_copy_queue_drain_off() TO service_role;

CREATE OR REPLACE FUNCTION public.post_copy_queue_notify()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_url text;
  v_fresh boolean;
BEGIN
  IF NEW.deleted_at IS NOT NULL THEN RETURN NEW; END IF;
  IF coalesce(NEW.copy, '') <> '' THEN RETURN NEW; END IF;
  IF coalesce(NEW.ai_phase, 'idea') NOT IN (
    'idea', 'copy_failed', 'copy_failed_retryable', 'copy_running'
  ) THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'UPDATE'
     AND coalesce(OLD.ai_phase, 'idea') = coalesce(NEW.ai_phase, 'idea')
     AND coalesce(OLD.copy, '') = coalesce(NEW.copy, '') THEN
    RETURN NEW;
  END IF;

  UPDATE public.post_copy_queue_state
     SET last_notified_at = now()
   WHERE id
     AND (last_notified_at IS NULL OR last_notified_at < now() - interval '20 seconds')
  RETURNING true INTO v_fresh;

  PERFORM public.post_copy_queue_drain_on();

  IF NOT coalesce(v_fresh, false) THEN RETURN NEW; END IF;

  SELECT rtrim(app_url, '/') INTO v_url FROM public.installation LIMIT 1;
  IF v_url IS NULL OR public.cron_secret() IS NULL THEN RETURN NEW; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_net') THEN RETURN NEW; END IF;

  PERFORM net.http_post(
    url := v_url || '/api/public/hooks/resume-post-content',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', public.cron_secret()
    ),
    body := '{}'::jsonb
  );
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.post_copy_queue_notify() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.post_copy_queue_notify() TO service_role;

-- ---------------------------------------------------------------------------
-- 20261001202029_8e2af377-d0d7-4d69-8412-a71e7672d139.sql
-- ---------------------------------------------------------------------------
ALTER TABLE public.posts
  ADD COLUMN IF NOT EXISTS source_ai_job_id uuid REFERENCES public.ai_jobs(id) ON DELETE SET NULL;

CREATE UNIQUE INDEX IF NOT EXISTS posts_source_ai_job_unique_idx
  ON public.posts (source_ai_job_id)
  WHERE source_ai_job_id IS NOT NULL;

-- ---------------------------------------------------------------------------
-- 20261007161731_cd54d7e5-5081-4ebe-bd23-b2571ec592be.sql
-- ---------------------------------------------------------------------------
CREATE TABLE public.ai_provider_finance (brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE, provider text NOT NULL, blocked boolean NOT NULL DEFAULT false, reason text, generation bigint NOT NULL DEFAULT 0, created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), PRIMARY KEY(brand_id,provider));
GRANT SELECT ON public.ai_provider_finance TO authenticated; GRANT ALL ON public.ai_provider_finance TO service_role; REVOKE ALL ON public.ai_provider_finance FROM anon, PUBLIC;
ALTER TABLE public.ai_provider_finance ENABLE ROW LEVEL SECURITY;
CREATE POLICY finance_member_read ON public.ai_provider_finance FOR SELECT TO authenticated USING(public.is_brand_member(brand_id,auth.uid()));
CREATE TABLE public.ai_budget_alert_settings (brand_id uuid PRIMARY KEY REFERENCES public.brands(id) ON DELETE CASCADE, thresholds integer[] NOT NULL DEFAULT ARRAY[80,95,100], created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now());
GRANT SELECT,INSERT,UPDATE ON public.ai_budget_alert_settings TO authenticated; GRANT ALL ON public.ai_budget_alert_settings TO service_role; REVOKE ALL ON public.ai_budget_alert_settings FROM anon,PUBLIC;
ALTER TABLE public.ai_budget_alert_settings ENABLE ROW LEVEL SECURITY;
CREATE POLICY budget_admin_read ON public.ai_budget_alert_settings FOR SELECT TO authenticated USING(public.is_super_admin(auth.uid()) OR EXISTS(SELECT 1 FROM public.brand_members m WHERE m.brand_id=ai_budget_alert_settings.brand_id AND m.user_id=auth.uid() AND m.is_active AND m.role IN ('owner','admin')));
CREATE POLICY budget_admin_write ON public.ai_budget_alert_settings FOR ALL TO authenticated USING(public.is_super_admin(auth.uid()) OR EXISTS(SELECT 1 FROM public.brand_members m WHERE m.brand_id=ai_budget_alert_settings.brand_id AND m.user_id=auth.uid() AND m.is_active AND m.role IN ('owner','admin'))) WITH CHECK(public.is_super_admin(auth.uid()) OR EXISTS(SELECT 1 FROM public.brand_members m WHERE m.brand_id=ai_budget_alert_settings.brand_id AND m.user_id=auth.uid() AND m.is_active AND m.role IN ('owner','admin')));
CREATE TABLE public.ai_finance_alert_events (brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE, event_key text NOT NULL, created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), PRIMARY KEY(brand_id,event_key));
GRANT ALL ON public.ai_finance_alert_events TO service_role; REVOKE ALL ON public.ai_finance_alert_events FROM anon,authenticated,PUBLIC;
ALTER TABLE public.ai_finance_alert_events ENABLE ROW LEVEL SECURITY;
CREATE OR REPLACE FUNCTION public.ai_finance_validate_settings() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$ BEGIN IF cardinality(NEW.thresholds)<>3 OR NEW.thresholds[1]<1 OR NEW.thresholds[1]>=NEW.thresholds[2] OR NEW.thresholds[2]>=NEW.thresholds[3] OR NEW.thresholds[3]>100 OR array_position(NEW.thresholds,NULL) IS NOT NULL THEN RAISE EXCEPTION 'Faixas inválidas'; END IF; NEW.updated_at=now(); RETURN NEW; END $$;
REVOKE ALL ON FUNCTION public.ai_finance_validate_settings() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER ai_budget_settings_validate BEFORE INSERT OR UPDATE ON public.ai_budget_alert_settings FOR EACH ROW EXECUTE FUNCTION public.ai_finance_validate_settings();
CREATE OR REPLACE FUNCTION public.ai_finance_notify(_brand uuid,_key text,_title text,_body text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$ BEGIN INSERT INTO public.ai_finance_alert_events(brand_id,event_key) VALUES(_brand,_key) ON CONFLICT DO NOTHING; IF NOT FOUND THEN RETURN; END IF; INSERT INTO public.notifications(user_id,brand_id,kind,title,body,href,payload) SELECT m.user_id,_brand,'system',_title,_body,'/connections',jsonb_build_object('source','ai_finance') FROM public.brand_members m WHERE m.brand_id=_brand AND m.is_active AND m.role IN ('owner','admin'); END $$;
REVOKE ALL ON FUNCTION public.ai_finance_notify(uuid,text,text,text) FROM PUBLIC,anon,authenticated; GRANT EXECUTE ON FUNCTION public.ai_finance_notify(uuid,text,text,text) TO service_role;
CREATE OR REPLACE FUNCTION public.ai_finance_block(_brand uuid,_provider text,_reason text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$ DECLARE _generation bigint; BEGIN IF _provider NOT IN ('openai','anthropic','gemini','groq') OR _reason NOT IN ('provider_credit','provider_financial_limit') THEN RAISE EXCEPTION 'Estado inválido'; END IF; INSERT INTO public.ai_provider_finance(brand_id,provider,blocked,reason,generation) VALUES(_brand,_provider,true,_reason,1) ON CONFLICT(brand_id,provider) DO UPDATE SET blocked=true,reason=excluded.reason,generation=ai_provider_finance.generation+CASE WHEN ai_provider_finance.blocked THEN 0 ELSE 1 END,updated_at=now() RETURNING generation INTO _generation; PERFORM public.ai_finance_notify(_brand,'provider:'||_provider||':'||_generation,'IA sem crédito ou limite financeiro atingido',_provider||': solicite a reposição do saldo ou revisão do limite financeiro no provedor.'); END $$;
REVOKE ALL ON FUNCTION public.ai_finance_block(uuid,text,text) FROM PUBLIC,anon,authenticated; GRANT EXECUTE ON FUNCTION public.ai_finance_block(uuid,text,text) TO service_role;
CREATE OR REPLACE FUNCTION public.ai_budget_evaluate(_brand uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$ DECLARE _budget numeric; _spent numeric; _thresholds integer[]; _threshold integer; _month text; _start timestamptz; BEGIN PERFORM pg_advisory_xact_lock(hashtextextended(_brand::text,771)); SELECT monthly_budget_usd INTO _budget FROM public.brand_connections WHERE brand_id=_brand; IF coalesce(_budget,0)<=0 THEN RETURN; END IF; _start=date_trunc('month',now() AT TIME ZONE 'America/Sao_Paulo') AT TIME ZONE 'America/Sao_Paulo'; _month=to_char(_start AT TIME ZONE 'America/Sao_Paulo','YYYY-MM'); SELECT coalesce(sum(cost_usd),0) INTO _spent FROM public.brand_ai_usage WHERE brand_id=_brand AND created_at>=_start; SELECT thresholds INTO _thresholds FROM public.ai_budget_alert_settings WHERE brand_id=_brand; FOREACH _threshold IN ARRAY coalesce(_thresholds,ARRAY[80,95,100]) LOOP IF _spent*100>=_budget*_threshold THEN PERFORM public.ai_finance_notify(_brand,'budget:'||_month||':'||_threshold,'IA: '||_threshold||'% do orçamento mensal','Consumo estimado registrado no Unitos: US$ '||round(_spent,2)||' de US$ '||round(_budget,2)||'. Não representa saldo do provedor.'); END IF; END LOOP; END $$;
REVOKE ALL ON FUNCTION public.ai_budget_evaluate(uuid) FROM PUBLIC,anon,authenticated; GRANT EXECUTE ON FUNCTION public.ai_budget_evaluate(uuid) TO service_role;
CREATE OR REPLACE FUNCTION public.ai_finance_usage_trigger() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$ BEGIN PERFORM public.ai_budget_evaluate(NEW.brand_id); RETURN NEW; END $$;
REVOKE ALL ON FUNCTION public.ai_finance_usage_trigger() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER ai_usage_budget_alert AFTER INSERT ON public.brand_ai_usage FOR EACH ROW EXECUTE FUNCTION public.ai_finance_usage_trigger();
CREATE TRIGGER ai_connection_budget_alert AFTER INSERT OR UPDATE OF monthly_budget_usd ON public.brand_connections FOR EACH ROW EXECUTE FUNCTION public.ai_finance_usage_trigger();
CREATE TRIGGER ai_threshold_budget_alert AFTER INSERT OR UPDATE ON public.ai_budget_alert_settings FOR EACH ROW EXECUTE FUNCTION public.ai_finance_usage_trigger();
CREATE TRIGGER ai_finance_updated_at BEFORE UPDATE ON public.ai_provider_finance FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
CREATE TRIGGER ai_finance_events_updated_at BEFORE UPDATE ON public.ai_finance_alert_events FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- ---------------------------------------------------------------------------
-- 20261007164303_3188dd1d-5c2b-4fe1-a98a-efcf5165ba52.sql
-- ---------------------------------------------------------------------------
CREATE POLICY finance_events_service_only ON public.ai_finance_alert_events FOR ALL TO service_role USING(true) WITH CHECK(true);

-- ---------------------------------------------------------------------------
-- 20261007164859_840b92f8-37a3-47be-adb3-0654896c2a64.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.ai_finance_validate_settings() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$ BEGIN IF array_ndims(NEW.thresholds) IS DISTINCT FROM 1 OR array_lower(NEW.thresholds,1) IS DISTINCT FROM 1 OR cardinality(NEW.thresholds)<>3 OR NEW.thresholds[1]<1 OR NEW.thresholds[1]>=NEW.thresholds[2] OR NEW.thresholds[2]>=NEW.thresholds[3] OR NEW.thresholds[3]>100 OR array_position(NEW.thresholds,NULL) IS NOT NULL THEN RAISE EXCEPTION 'Faixas inválidas'; END IF; NEW.updated_at=now(); RETURN NEW; END $$;
REVOKE ALL ON FUNCTION public.ai_finance_validate_settings() FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION public.ai_finance_block(_brand uuid,_provider text,_reason text) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$ DECLARE _generation bigint; _label text; _body text; BEGIN IF _provider IS NULL OR _reason IS NULL OR _provider NOT IN ('openai','anthropic','gemini','groq') OR _reason NOT IN ('provider_credit','provider_financial_limit') THEN RAISE EXCEPTION 'Estado inválido'; END IF; _label=CASE _provider WHEN 'openai' THEN 'OpenAI' WHEN 'anthropic' THEN 'Anthropic' WHEN 'gemini' THEN 'Gemini' WHEN 'groq' THEN 'Groq' END; _body=CASE _reason WHEN 'provider_credit' THEN 'Créditos insuficientes na '||_label||'. Solicite ao administrador a reposição do saldo para continuar.' ELSE 'Limite financeiro atingido na '||_label||'. Solicite ao administrador a revisão do limite no provedor para continuar.' END; INSERT INTO public.ai_provider_finance(brand_id,provider,blocked,reason,generation) VALUES(_brand,_provider,true,_reason,1) ON CONFLICT(brand_id,provider) DO UPDATE SET blocked=true,reason=excluded.reason,generation=ai_provider_finance.generation+CASE WHEN ai_provider_finance.blocked THEN 0 ELSE 1 END,updated_at=now() RETURNING generation INTO _generation; PERFORM public.ai_finance_notify(_brand,'provider:'||_provider||':'||_generation,'Disponibilidade financeira de IA: '||_label,_body); END $$;
REVOKE ALL ON FUNCTION public.ai_finance_block(uuid,text,text) FROM PUBLIC,anon,authenticated; GRANT EXECUTE ON FUNCTION public.ai_finance_block(uuid,text,text) TO service_role;

-- ---------------------------------------------------------------------------
-- 20261015013546_e1d5b4e2-a352-464b-b42a-e11740773fd2.sql
-- ---------------------------------------------------------------------------
CREATE TABLE public.production_stage_defaults (
 brand_id uuid PRIMARY KEY REFERENCES public.brands(id) ON DELETE CASCADE,
 stages jsonb NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
REVOKE ALL ON public.production_stage_defaults FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.production_stage_defaults TO authenticated;
GRANT ALL ON public.production_stage_defaults TO service_role;
ALTER TABLE public.production_stage_defaults ENABLE ROW LEVEL SECURITY;
CREATE POLICY stage_defaults_read ON public.production_stage_defaults FOR SELECT TO authenticated USING (public.app_access_role(auth.uid(),brand_id) IN ('super_admin','admin','manager','user'));
CREATE TRIGGER stage_defaults_updated BEFORE UPDATE ON public.production_stage_defaults FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE TABLE public.production_stage_applications (
 id uuid PRIMARY KEY, brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
 actor_id uuid NOT NULL, request jsonb NOT NULL, result jsonb NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now()
);
REVOKE ALL ON public.production_stage_applications FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.production_stage_applications TO authenticated;
GRANT ALL ON public.production_stage_applications TO service_role;
ALTER TABLE public.production_stage_applications ENABLE ROW LEVEL SECURITY;
CREATE POLICY stage_applications_read ON public.production_stage_applications FOR SELECT TO authenticated USING (actor_id=auth.uid() AND public.app_access_role(auth.uid(),brand_id) IN ('super_admin','admin'));
CREATE TRIGGER stage_applications_updated BEFORE UPDATE ON public.production_stage_applications FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();
ALTER TABLE public.content_pipelines ADD COLUMN follows_brand_default boolean NOT NULL DEFAULT false;

CREATE FUNCTION public.production_stages_validate(_stages jsonb) RETURNS void LANGUAGE plpgsql SET search_path=public AS $$
DECLARE s jsonb;
BEGIN
 IF jsonb_typeof(_stages) IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'invalid_production_stages'; END IF;
 IF jsonb_array_length(_stages) NOT BETWEEN 1 AND 40 THEN RAISE EXCEPTION 'invalid_production_stages'; END IF;
 IF (SELECT count(DISTINCT x->>'key') FROM jsonb_array_elements(_stages) x) <> jsonb_array_length(_stages) THEN RAISE EXCEPTION 'duplicate_production_stage_key'; END IF;
 FOR s IN SELECT * FROM jsonb_array_elements(_stages) LOOP
  IF coalesce(s->>'key','') !~ '^[a-z0-9][a-z0-9_-]{0,79}$' OR length(btrim(coalesce(s->>'label',''))) NOT BETWEEN 1 AND 40
   OR coalesce(s->>'color','') NOT IN ('muted','indigo','violet','amber','emerald','sky','rose','cyan')
   OR jsonb_typeof(s->'is_terminal') IS DISTINCT FROM 'boolean'
   OR jsonb_typeof(s->'hide_in_portal') IS DISTINCT FROM 'boolean'
   OR jsonb_typeof(s->'enables_approval_link') IS DISTINCT FROM 'boolean'
   OR NOT (s ? 'sla_hours') THEN RAISE EXCEPTION 'invalid_production_stage'; END IF;
  IF s->'sla_hours' <> 'null'::jsonb AND (jsonb_typeof(s->'sla_hours') IS DISTINCT FROM 'number' OR (s->>'sla_hours')::numeric NOT BETWEEN 0 AND 8760 OR (s->>'sla_hours')::numeric <> trunc((s->>'sla_hours')::numeric)) THEN RAISE EXCEPTION 'invalid_production_sla'; END IF;
 END LOOP;
END; $$;
REVOKE ALL ON FUNCTION public.production_stages_validate(jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.production_stages_validate(jsonb) TO service_role;

CREATE FUNCTION public.production_stages_snapshot(_brand uuid) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT jsonb_build_object(
 'template',(SELECT stages FROM public.production_stage_defaults WHERE brand_id=_brand),
 'clients',coalesce((SELECT jsonb_agg(jsonb_build_object('id',id,'name',name) ORDER BY id) FROM public.clients WHERE brand_id=_brand),'[]'::jsonb),
 'pipelines',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY p.id) FROM public.content_pipelines p WHERE brand_id=_brand AND is_default AND deleted_at IS NULL),'[]'::jsonb),
 'stages',coalesce((SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) FROM public.content_pipeline_stages s JOIN public.content_pipelines p ON p.id=s.pipeline_id WHERE p.brand_id=_brand AND p.is_default AND p.deleted_at IS NULL),'[]'::jsonb),
 'posts',coalesce((SELECT jsonb_agg(jsonb_build_object('id',x.id,'pipeline_id',x.pipeline_id,'stage_id',x.stage_id,'deleted_at',x.deleted_at) ORDER BY x.id) FROM public.posts x JOIN public.content_pipelines p ON p.id=x.pipeline_id WHERE p.brand_id=_brand AND p.is_default AND p.deleted_at IS NULL),'[]'::jsonb));
$$;
REVOKE ALL ON FUNCTION public.production_stages_snapshot(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.production_stages_snapshot(uuid) TO service_role;

CREATE FUNCTION public.production_stages_preview(_brand uuid,_stages jsonb,_keep_exceptions boolean DEFAULT true,_mapping jsonb DEFAULT '{}'::jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE snap jsonb; p jsonb; s jsonb; target jsonb; changes jsonb; clients jsonb:='[]'; n int; dest text; blocked boolean:=false; skip boolean;
BEGIN
 IF auth.uid() IS NULL OR coalesce(public.app_access_role(auth.uid(),_brand),'') NOT IN ('super_admin','admin') THEN RAISE EXCEPTION 'production_stages_forbidden'; END IF;
 PERFORM public.production_stages_validate(_stages);
 IF jsonb_typeof(_mapping) IS DISTINCT FROM 'object' OR _keep_exceptions IS NULL THEN RAISE EXCEPTION 'invalid_production_mapping'; END IF;
 snap:=public.production_stages_snapshot(_brand);
 FOR p IN SELECT * FROM jsonb_array_elements(snap->'pipelines') LOOP
  skip:=_keep_exceptions AND NOT (p->>'follows_brand_default')::boolean; changes:='[]';
  FOR target IN SELECT * FROM jsonb_array_elements(_stages) LOOP
   SELECT x INTO s FROM jsonb_array_elements(snap->'stages') x WHERE x->>'pipeline_id'=p->>'id' AND x->>'key'=target->>'key';
   IF s IS NULL THEN changes:=changes||jsonb_build_array(jsonb_build_object('kind','add','label',target->>'label','key',target->>'key'));
   ELSIF jsonb_build_object('key',s->'key','label',s->'label','color',s->'color','is_terminal',s->'is_terminal','hide_in_portal',s->'hide_in_portal','enables_approval_link',s->'enables_approval_link','sla_hours',coalesce(nullif(s->'sla_hours','null'::jsonb),to_jsonb((s->>'sla_days')::int*24),'null'::jsonb)) IS DISTINCT FROM target OR (s->>'position')::int <> ((SELECT ordinality FROM jsonb_array_elements(_stages) WITH ORDINALITY WHERE value->>'key'=target->>'key')-1)*1024 THEN
    changes:=changes||jsonb_build_array(jsonb_build_object('kind','update','label',target->>'label','previous',s->>'label','key',target->>'key'));
   END IF;
  END LOOP;
  FOR s IN SELECT x FROM jsonb_array_elements(snap->'stages') x WHERE x->>'pipeline_id'=p->>'id' AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(_stages) t WHERE t->>'key'=x->>'key') LOOP
   SELECT count(*) INTO n FROM jsonb_array_elements(snap->'posts') x WHERE x->>'stage_id'=s->>'id';
   dest:=_mapping->>(s->>'id');
   IF n>0 AND NOT skip AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(_stages) x WHERE x->>'key'=dest) THEN blocked:=true; END IF;
   changes:=changes||jsonb_build_array(jsonb_build_object('kind','remove','stageId',s->>'id','label',s->>'label','posts',n,'destination',dest));
  END LOOP;
  clients:=clients||jsonb_build_array(jsonb_build_object('clientId',p->>'client_id','name',(SELECT x->>'name' FROM jsonb_array_elements(snap->'clients') x WHERE x->>'id'=p->>'client_id'),'pipelineId',p->>'id','skipped',skip,'exception',NOT (p->>'follows_brand_default')::boolean,'changes',changes));
 END LOOP;
 FOR p IN SELECT x FROM jsonb_array_elements(snap->'clients') x WHERE NOT EXISTS(SELECT 1 FROM jsonb_array_elements(snap->'pipelines') y WHERE y->>'client_id'=x->>'id') LOOP
  clients:=clients||jsonb_build_array(jsonb_build_object('clientId',p->>'id','name',p->>'name','pipelineId',null,'skipped',false,'exception',false,'changes',(SELECT jsonb_agg(jsonb_build_object('kind','add','label',x->>'label','key',x->>'key')) FROM jsonb_array_elements(_stages) x)));
 END LOOP;
 RETURN jsonb_build_object('fingerprint',md5(snap::text),'clients',clients,'blocked',blocked);
END; $$;
REVOKE ALL ON FUNCTION public.production_stages_preview(uuid,jsonb,boolean,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.production_stages_preview(uuid,jsonb,boolean,jsonb) TO authenticated,service_role;

CREATE FUNCTION public.production_stages_save(_brand uuid,_stages jsonb) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
BEGIN
 IF auth.uid() IS NULL OR coalesce(public.app_access_role(auth.uid(),_brand),'') NOT IN ('super_admin','admin') THEN RAISE EXCEPTION 'production_stages_forbidden'; END IF;
 PERFORM public.production_stages_validate(_stages);
 PERFORM pg_advisory_xact_lock(hashtextextended('production-stages:'||_brand::text,0));
 INSERT INTO public.production_stage_defaults(brand_id,stages) VALUES(_brand,_stages) ON CONFLICT(brand_id) DO UPDATE SET stages=excluded.stages;
END; $$;
REVOKE ALL ON FUNCTION public.production_stages_save(uuid,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.production_stages_save(uuid,jsonb) TO authenticated,service_role;

CREATE FUNCTION public.production_stages_apply(_brand uuid,_stages jsonb,_keep_exceptions boolean,_mapping jsonb,_fingerprint text,_operation uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE prior public.production_stage_applications; request jsonb; preview jsonb; c jsonb; s jsonb; old public.content_pipeline_stages; pipe uuid; dest uuid; result jsonb; applied int:=0; moved int:=0; affected int; pos int;
BEGIN
 IF auth.uid() IS NULL OR coalesce(public.app_access_role(auth.uid(),_brand),'') NOT IN ('super_admin','admin') THEN RAISE EXCEPTION 'production_stages_forbidden'; END IF;
 IF _operation IS NULL OR _fingerprint IS NULL THEN RAISE EXCEPTION 'production_preview_required'; END IF;
 request:=jsonb_build_object('stages',_stages,'keep',_keep_exceptions,'mapping',_mapping,'fingerprint',_fingerprint);
 PERFORM pg_advisory_xact_lock(hashtextextended('production-stages:'||_brand::text,0));
 SELECT * INTO prior FROM public.production_stage_applications WHERE id=_operation;
 IF FOUND THEN
  IF prior.brand_id<>_brand OR prior.actor_id<>auth.uid() OR prior.request<>request THEN RAISE EXCEPTION 'production_operation_conflict'; END IF;
  RETURN prior.result;
 END IF;
 PERFORM id FROM public.clients WHERE brand_id=_brand ORDER BY id FOR UPDATE;
 PERFORM id FROM public.content_pipelines WHERE brand_id=_brand AND is_default AND deleted_at IS NULL ORDER BY id FOR UPDATE;
 PERFORM s.id FROM public.content_pipeline_stages s JOIN public.content_pipelines p ON p.id=s.pipeline_id WHERE p.brand_id=_brand AND p.is_default AND p.deleted_at IS NULL ORDER BY s.id FOR UPDATE OF s;
 PERFORM x.id FROM public.posts x JOIN public.content_pipelines p ON p.id=x.pipeline_id WHERE p.brand_id=_brand AND p.is_default AND p.deleted_at IS NULL ORDER BY x.id FOR UPDATE OF x;
 preview:=public.production_stages_preview(_brand,_stages,_keep_exceptions,_mapping);
 IF preview->>'fingerprint'<>_fingerprint THEN RAISE EXCEPTION 'production_preview_stale'; END IF;
 IF (preview->>'blocked')::boolean THEN RAISE EXCEPTION 'production_destination_required'; END IF;
 PERFORM public.production_stages_save(_brand,_stages);
 FOR c IN SELECT * FROM jsonb_array_elements(preview->'clients') LOOP
  IF (c->>'skipped')::boolean THEN CONTINUE; END IF;
  pipe:=(c->>'pipelineId')::uuid;
  IF pipe IS NULL THEN
   INSERT INTO public.content_pipelines(brand_id,client_id,name,slug,is_default,created_by,follows_brand_default) VALUES(_brand,(c->>'clientId')::uuid,'Pipeline principal','main',true,auth.uid(),true) RETURNING id INTO pipe;
  END IF;
  pos:=0;
  FOR s IN SELECT * FROM jsonb_array_elements(_stages) LOOP
   SELECT * INTO old FROM public.content_pipeline_stages WHERE pipeline_id=pipe AND key=s->>'key';
   IF FOUND THEN
    UPDATE public.content_pipeline_stages SET label=s->>'label',color=s->>'color',position=pos,is_terminal=(s->>'is_terminal')::boolean,hide_in_portal=(s->>'hide_in_portal')::boolean,enables_approval_link=(s->>'enables_approval_link')::boolean,sla_hours=(s->>'sla_hours')::int,sla_days=null WHERE id=old.id;
   ELSE
    INSERT INTO public.content_pipeline_stages(pipeline_id,key,label,color,position,is_terminal,hide_in_portal,enables_approval_link,sla_hours) VALUES(pipe,s->>'key',s->>'label',s->>'color',pos,(s->>'is_terminal')::boolean,(s->>'hide_in_portal')::boolean,(s->>'enables_approval_link')::boolean,(s->>'sla_hours')::int);
   END IF;
   pos:=pos+1024;
  END LOOP;
  FOR old IN SELECT * FROM public.content_pipeline_stages x WHERE pipeline_id=pipe AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(_stages) t WHERE t->>'key'=x.key) LOOP
   SELECT id INTO dest FROM public.content_pipeline_stages WHERE pipeline_id=pipe AND key=_mapping->>old.id::text;
   IF EXISTS(SELECT 1 FROM public.posts WHERE stage_id=old.id) AND dest IS NULL THEN RAISE EXCEPTION 'production_destination_required'; END IF;
   UPDATE public.posts SET stage_id=dest,stage_entered_at=now() WHERE stage_id=old.id;
   GET DIAGNOSTICS affected=ROW_COUNT; moved:=moved+affected;
   DELETE FROM public.content_pipeline_stages WHERE id=old.id;
  END LOOP;
  UPDATE public.content_pipelines SET follows_brand_default=true WHERE id=pipe;
  applied:=applied+1;
 END LOOP;
 result:=jsonb_build_object('clients',applied,'movedPosts',moved);
 INSERT INTO public.production_stage_applications(id,brand_id,actor_id,request,result) VALUES(_operation,_brand,auth.uid(),request,result);
 RETURN result;
END; $$;
REVOKE ALL ON FUNCTION public.production_stages_apply(uuid,jsonb,boolean,jsonb,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.production_stages_apply(uuid,jsonb,boolean,jsonb,text,uuid) TO authenticated,service_role;

CREATE FUNCTION public.production_pipeline_exception(_pipeline uuid,_exception boolean) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE b uuid;
BEGIN
 SELECT brand_id INTO b FROM public.content_pipelines WHERE id=_pipeline AND deleted_at IS NULL;
 IF b IS NULL OR auth.uid() IS NULL OR coalesce(public.app_access_role(auth.uid(),b),'') NOT IN ('super_admin','admin') THEN RAISE EXCEPTION 'production_stages_forbidden'; END IF;
 IF _exception IS DISTINCT FROM true THEN RAISE EXCEPTION 'production_preview_required'; END IF;
 UPDATE public.content_pipelines SET follows_brand_default=false WHERE id=_pipeline;
END; $$;
REVOKE ALL ON FUNCTION public.production_pipeline_exception(uuid,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.production_pipeline_exception(uuid,boolean) TO authenticated,service_role;

CREATE FUNCTION public.production_new_client_pipeline() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE template jsonb; s jsonb; pipe uuid; pos int:=0;
BEGIN
 PERFORM pg_advisory_xact_lock(hashtextextended('production-stages:'||NEW.brand_id::text,0));
 SELECT stages INTO template FROM public.production_stage_defaults WHERE brand_id=NEW.brand_id;
 IF template IS NULL THEN RETURN NEW; END IF;
 INSERT INTO public.content_pipelines(brand_id,client_id,name,slug,is_default,created_by,follows_brand_default) VALUES(NEW.brand_id,NEW.id,'Pipeline principal','main',true,auth.uid(),true) RETURNING id INTO pipe;
 FOR s IN SELECT * FROM jsonb_array_elements(template) LOOP
  INSERT INTO public.content_pipeline_stages(pipeline_id,key,label,color,position,is_terminal,hide_in_portal,enables_approval_link,sla_hours) VALUES(pipe,s->>'key',s->>'label',s->>'color',pos,(s->>'is_terminal')::boolean,(s->>'hide_in_portal')::boolean,(s->>'enables_approval_link')::boolean,(s->>'sla_hours')::int); pos:=pos+1024;
 END LOOP;
 RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.production_new_client_pipeline() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.production_new_client_pipeline() TO service_role;
CREATE TRIGGER production_new_client_pipeline AFTER INSERT ON public.clients FOR EACH ROW EXECUTE FUNCTION public.production_new_client_pipeline();

-- ---------------------------------------------------------------------------
-- 20261015013807_e63d8e36-33bc-4c92-a852-ade3ef2114fa.sql
-- ---------------------------------------------------------------------------
COMMENT ON FUNCTION public.production_stages_preview(uuid,jsonb,boolean,jsonb) IS 'Intentional authenticated SECURITY DEFINER RPC: auth.uid and workspace-scoped app_access_role admin/super_admin checked before any read; anon/PUBLIC denied.';
COMMENT ON FUNCTION public.production_stages_save(uuid,jsonb) IS 'Intentional authenticated SECURITY DEFINER RPC: workspace admin/super_admin guard before writing; anon/PUBLIC denied.';
COMMENT ON FUNCTION public.production_stages_apply(uuid,jsonb,boolean,jsonb,text,uuid) IS 'Intentional authenticated SECURITY DEFINER RPC: workspace admin/super_admin guard, stale-preview check, transaction and idempotent actor-scoped operation; anon/PUBLIC denied.';
COMMENT ON FUNCTION public.production_pipeline_exception(uuid,boolean) IS 'Intentional authenticated SECURITY DEFINER RPC: workspace admin/super_admin guard; only marking an exception allowed, never bypassing preview to inherit.';
CREATE FUNCTION public.production_stage_local_exception() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE pipe uuid;
BEGIN
 pipe:=CASE WHEN TG_OP='DELETE' THEN OLD.pipeline_id ELSE NEW.pipeline_id END;
 UPDATE public.content_pipelines SET follows_brand_default=false WHERE id=pipe AND follows_brand_default;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF;
 RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.production_stage_local_exception() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.production_stage_local_exception() TO service_role;
CREATE TRIGGER production_stage_local_exception AFTER INSERT OR UPDATE OR DELETE ON public.content_pipeline_stages FOR EACH ROW EXECUTE FUNCTION public.production_stage_local_exception();
CREATE FUNCTION public.production_pipeline_flag_guard() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
BEGIN
 IF TG_OP='INSERT' THEN
  IF NEW.follows_brand_default AND current_user NOT IN ('postgres','service_role','supabase_admin') THEN RAISE EXCEPTION 'production_preview_required'; END IF;
 ELSIF NEW.follows_brand_default IS DISTINCT FROM OLD.follows_brand_default AND current_user NOT IN ('postgres','service_role','supabase_admin') THEN RAISE EXCEPTION 'production_preview_required';
 END IF;
 RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.production_pipeline_flag_guard() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.production_pipeline_flag_guard() TO service_role;
CREATE TRIGGER production_pipeline_flag_guard BEFORE INSERT OR UPDATE ON public.content_pipelines FOR EACH ROW EXECUTE FUNCTION public.production_pipeline_flag_guard();
-- Stage insertion marks a local exception, so restore inheritance only after the full new-client template is installed.
CREATE OR REPLACE FUNCTION public.production_new_client_pipeline() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE template jsonb; s jsonb; pipe uuid; pos int:=0;
BEGIN
 PERFORM pg_advisory_xact_lock(hashtextextended('production-stages:'||NEW.brand_id::text,0));
 SELECT stages INTO template FROM public.production_stage_defaults WHERE brand_id=NEW.brand_id;
 IF template IS NULL THEN RETURN NEW; END IF;
 INSERT INTO public.content_pipelines(brand_id,client_id,name,slug,is_default,created_by) VALUES(NEW.brand_id,NEW.id,'Pipeline principal','main',true,auth.uid()) RETURNING id INTO pipe;
 FOR s IN SELECT * FROM jsonb_array_elements(template) LOOP
  INSERT INTO public.content_pipeline_stages(pipeline_id,key,label,color,position,is_terminal,hide_in_portal,enables_approval_link,sla_hours) VALUES(pipe,s->>'key',s->>'label',s->>'color',pos,(s->>'is_terminal')::boolean,(s->>'hide_in_portal')::boolean,(s->>'enables_approval_link')::boolean,(s->>'sla_hours')::int); pos:=pos+1024;
 END LOOP;
 UPDATE public.content_pipelines SET follows_brand_default=true WHERE id=pipe;
 RETURN NEW;
END; $$;

-- ---------------------------------------------------------------------------
-- 20261015014432_a1aa295c-00d9-4409-b34f-93456b9dfcfc.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.production_pipeline_flag_guard() RETURNS trigger LANGUAGE plpgsql SET search_path=public AS $$
DECLARE trusted boolean;
BEGIN
 trusted:=current_user='service_role' OR current_user=pg_get_userbyid((SELECT relowner FROM pg_class WHERE oid='public.content_pipelines'::regclass));
 IF TG_OP='INSERT' THEN
  IF NEW.follows_brand_default AND NOT trusted THEN RAISE EXCEPTION 'production_preview_required'; END IF;
 ELSIF NEW.follows_brand_default IS DISTINCT FROM OLD.follows_brand_default AND NOT trusted THEN RAISE EXCEPTION 'production_preview_required';
 END IF;
 RETURN NEW;
END; $$;

-- ---------------------------------------------------------------------------
-- 20261015014549_6685e587-0de9-4c4a-a1bc-12e35af14b29.sql
-- ---------------------------------------------------------------------------
ALTER FUNCTION public.production_stages_preview(uuid,jsonb,boolean,jsonb) RENAME TO production_stages_preview_state;
REVOKE ALL ON FUNCTION public.production_stages_preview_state(uuid,jsonb,boolean,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.production_stages_preview_state(uuid,jsonb,boolean,jsonb) TO service_role;
CREATE FUNCTION public.production_stages_preview(_brand uuid,_stages jsonb,_keep_exceptions boolean DEFAULT true,_mapping jsonb DEFAULT '{}'::jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE result jsonb;
BEGIN
 IF auth.uid() IS NULL OR coalesce(public.app_access_role(auth.uid(),_brand),'') NOT IN ('super_admin','admin') THEN RAISE EXCEPTION 'production_stages_forbidden'; END IF;
 result:=public.production_stages_preview_state(_brand,_stages,_keep_exceptions,_mapping);
 RETURN jsonb_set(result,'{fingerprint}',to_jsonb(md5((result->>'fingerprint')||_stages::text||_keep_exceptions::text)));
END; $$;
REVOKE ALL ON FUNCTION public.production_stages_preview(uuid,jsonb,boolean,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.production_stages_preview(uuid,jsonb,boolean,jsonb) TO authenticated,service_role;
COMMENT ON FUNCTION public.production_stages_preview(uuid,jsonb,boolean,jsonb) IS 'Intentional authenticated administrative RPC: explicit auth.uid/workspace role guard; fingerprint binds state, proposed stages and exception option. PUBLIC/anon denied.';

-- ---------------------------------------------------------------------------
-- 20261015020440_bbac67ce-6cf4-412e-82fe-7089499abcc0.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.production_stages_snapshot(_brand uuid) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT jsonb_build_object(
 'template',(SELECT stages FROM public.production_stage_defaults WHERE brand_id=_brand),
 'clients',coalesce((SELECT jsonb_agg(jsonb_build_object('id',id,'name',coalesce(nullif(btrim(name),''),'Cliente sem nome')) ORDER BY id) FROM public.clients WHERE brand_id=_brand),'[]'::jsonb),
 'pipelines',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY p.id) FROM public.content_pipelines p JOIN public.clients c ON c.id=p.client_id AND c.brand_id=_brand WHERE p.brand_id=_brand AND p.is_default AND p.deleted_at IS NULL),'[]'::jsonb),
 'stages',coalesce((SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) FROM public.content_pipeline_stages s JOIN public.content_pipelines p ON p.id=s.pipeline_id JOIN public.clients c ON c.id=p.client_id AND c.brand_id=_brand WHERE p.brand_id=_brand AND p.is_default AND p.deleted_at IS NULL),'[]'::jsonb),
 'posts',coalesce((SELECT jsonb_agg(jsonb_build_object('id',x.id,'pipeline_id',x.pipeline_id,'stage_id',x.stage_id,'deleted_at',x.deleted_at) ORDER BY x.id) FROM public.posts x JOIN public.content_pipelines p ON p.id=x.pipeline_id JOIN public.clients c ON c.id=p.client_id AND c.brand_id=_brand WHERE p.brand_id=_brand AND p.is_default AND p.deleted_at IS NULL),'[]'::jsonb),
 'ignored',(SELECT count(*) FROM public.content_pipelines p WHERE p.brand_id=_brand AND p.is_default AND p.deleted_at IS NULL AND NOT EXISTS(SELECT 1 FROM public.clients c WHERE c.id=p.client_id AND c.brand_id=_brand)));
$$;
REVOKE ALL ON FUNCTION public.production_stages_snapshot(uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.production_stages_snapshot(uuid) TO service_role;

-- ---------------------------------------------------------------------------
-- 20261015115619_80119cfb-d6a9-448a-923f-f4ec0089951f.sql
-- ---------------------------------------------------------------------------
CREATE TABLE public.production_stage_post_snapshots (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 operation_id uuid NOT NULL,
 brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
 post_id uuid NOT NULL,
 pipeline_id uuid NOT NULL,
 previous_stage_key text NOT NULL,
 previous_stage_label text NOT NULL,
 new_stage_key text NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX production_stage_post_snapshots_op ON public.production_stage_post_snapshots(operation_id);
REVOKE ALL ON public.production_stage_post_snapshots FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.production_stage_post_snapshots TO authenticated;
GRANT ALL ON public.production_stage_post_snapshots TO service_role;
ALTER TABLE public.production_stage_post_snapshots ENABLE ROW LEVEL SECURITY;
CREATE POLICY stage_post_snapshots_read ON public.production_stage_post_snapshots FOR SELECT TO authenticated USING (public.app_access_role(auth.uid(),brand_id) IN ('super_admin','admin'));
CREATE TRIGGER stage_post_snapshots_updated BEFORE UPDATE ON public.production_stage_post_snapshots FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE OR REPLACE FUNCTION public.production_stages_preview(_brand uuid,_stages jsonb,_keep_exceptions boolean DEFAULT true,_mapping jsonb DEFAULT '{}'::jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE snap jsonb; p jsonb; s jsonb; target jsonb; changes jsonb; clients jsonb:='[]'; n int; dest text; blocked boolean:=false; skip boolean:=false;
BEGIN
 IF auth.uid() IS NULL OR coalesce(public.app_access_role(auth.uid(),_brand),'') NOT IN ('super_admin','admin') THEN RAISE EXCEPTION 'production_stages_forbidden'; END IF;
 PERFORM public.production_stages_validate(_stages);
 IF jsonb_typeof(_mapping) IS DISTINCT FROM 'object' OR _keep_exceptions IS NULL THEN RAISE EXCEPTION 'invalid_production_mapping'; END IF;
 snap:=public.production_stages_snapshot(_brand);
 FOR p IN SELECT * FROM jsonb_array_elements(snap->'pipelines') LOOP
  changes:='[]';
  FOR target IN SELECT * FROM jsonb_array_elements(_stages) LOOP
   SELECT x INTO s FROM jsonb_array_elements(snap->'stages') x WHERE x->>'pipeline_id'=p->>'id' AND x->>'key'=target->>'key';
   IF s IS NULL THEN changes:=changes||jsonb_build_array(jsonb_build_object('kind','add','label',target->>'label','key',target->>'key'));
   ELSIF jsonb_build_object('key',s->'key','label',s->'label','color',s->'color','is_terminal',s->'is_terminal','hide_in_portal',s->'hide_in_portal','enables_approval_link',s->'enables_approval_link','sla_hours',coalesce(nullif(s->'sla_hours','null'::jsonb),to_jsonb((s->>'sla_days')::int*24),'null'::jsonb)) IS DISTINCT FROM target OR (s->>'position')::int <> ((SELECT ordinality FROM jsonb_array_elements(_stages) WITH ORDINALITY WHERE value->>'key'=target->>'key')-1)*1024 THEN
    changes:=changes||jsonb_build_array(jsonb_build_object('kind','update','label',target->>'label','previous',s->>'label','key',target->>'key'));
   END IF;
  END LOOP;
  FOR s IN SELECT x FROM jsonb_array_elements(snap->'stages') x WHERE x->>'pipeline_id'=p->>'id' AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(_stages) t WHERE t->>'key'=x->>'key') LOOP
   SELECT count(*) INTO n FROM jsonb_array_elements(snap->'posts') x WHERE x->>'stage_id'=s->>'id';
   dest:=_mapping->>(s->>'id');
   IF n>0 AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(_stages) x WHERE x->>'key'=dest) THEN blocked:=true; END IF;
   changes:=changes||jsonb_build_array(jsonb_build_object('kind','remove','stageId',s->>'id','label',s->>'label','posts',n,'destination',dest));
  END LOOP;
  clients:=clients||jsonb_build_array(jsonb_build_object('clientId',p->>'client_id','name',(SELECT x->>'name' FROM jsonb_array_elements(snap->'clients') x WHERE x->>'id'=p->>'client_id'),'pipelineId',p->>'id','skipped',skip,'exception',NOT (p->>'follows_brand_default')::boolean,'changes',changes));
 END LOOP;
 FOR p IN SELECT x FROM jsonb_array_elements(snap->'clients') x WHERE NOT EXISTS(SELECT 1 FROM jsonb_array_elements(snap->'pipelines') y WHERE y->>'client_id'=x->>'id') LOOP
  clients:=clients||jsonb_build_array(jsonb_build_object('clientId',p->>'id','name',p->>'name','pipelineId',null,'skipped',false,'exception',false,'changes',(SELECT jsonb_agg(jsonb_build_object('kind','add','label',x->>'label','key',x->>'key')) FROM jsonb_array_elements(_stages) x)));
 END LOOP;
 RETURN jsonb_build_object('fingerprint',md5(snap::text),'clients',clients,'blocked',blocked);
END; $$;
REVOKE ALL ON FUNCTION public.production_stages_preview(uuid,jsonb,boolean,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.production_stages_preview(uuid,jsonb,boolean,jsonb) TO authenticated,service_role;

CREATE OR REPLACE FUNCTION public.production_stages_apply(_brand uuid,_stages jsonb,_keep_exceptions boolean,_mapping jsonb,_fingerprint text,_operation uuid) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE prior public.production_stage_applications; request jsonb; preview jsonb; c jsonb; s jsonb; old public.content_pipeline_stages; pipe uuid; dest uuid; result jsonb; applied int:=0; moved int:=0; affected int; pos int;
BEGIN
 IF auth.uid() IS NULL OR coalesce(public.app_access_role(auth.uid(),_brand),'') NOT IN ('super_admin','admin') THEN RAISE EXCEPTION 'production_stages_forbidden'; END IF;
 IF _operation IS NULL OR _fingerprint IS NULL THEN RAISE EXCEPTION 'production_preview_required'; END IF;
 request:=jsonb_build_object('stages',_stages,'keep',_keep_exceptions,'mapping',_mapping,'fingerprint',_fingerprint);
 PERFORM pg_advisory_xact_lock(hashtextextended('production-stages:'||_brand::text,0));
 SELECT * INTO prior FROM public.production_stage_applications WHERE id=_operation;
 IF FOUND THEN
  IF prior.brand_id<>_brand OR prior.actor_id<>auth.uid() OR prior.request<>request THEN RAISE EXCEPTION 'production_operation_conflict'; END IF;
  RETURN prior.result;
 END IF;
 PERFORM set_config('unitos.production_apply','on',true);
 PERFORM id FROM public.clients WHERE brand_id=_brand ORDER BY id FOR UPDATE;
 PERFORM id FROM public.content_pipelines WHERE brand_id=_brand AND is_default AND deleted_at IS NULL ORDER BY id FOR UPDATE;
 PERFORM s.id FROM public.content_pipeline_stages s JOIN public.content_pipelines p ON p.id=s.pipeline_id WHERE p.brand_id=_brand AND p.is_default AND p.deleted_at IS NULL ORDER BY s.id FOR UPDATE OF s;
 PERFORM x.id FROM public.posts x JOIN public.content_pipelines p ON p.id=x.pipeline_id WHERE p.brand_id=_brand AND p.is_default AND p.deleted_at IS NULL ORDER BY x.id FOR UPDATE OF x;
 preview:=public.production_stages_preview(_brand,_stages,_keep_exceptions,_mapping);
 IF preview->>'fingerprint'<>_fingerprint THEN RAISE EXCEPTION 'production_preview_stale'; END IF;
 IF (preview->>'blocked')::boolean THEN RAISE EXCEPTION 'production_destination_required'; END IF;
 PERFORM public.production_stages_save(_brand,_stages);
 FOR c IN SELECT * FROM jsonb_array_elements(preview->'clients') LOOP
  pipe:=(c->>'pipelineId')::uuid;
  IF pipe IS NULL THEN
   INSERT INTO public.content_pipelines(brand_id,client_id,name,slug,is_default,created_by,follows_brand_default) VALUES(_brand,(c->>'clientId')::uuid,'Pipeline principal','main',true,auth.uid(),true) RETURNING id INTO pipe;
  END IF;
  pos:=0;
  FOR s IN SELECT * FROM jsonb_array_elements(_stages) LOOP
   SELECT * INTO old FROM public.content_pipeline_stages WHERE pipeline_id=pipe AND key=s->>'key';
   IF FOUND THEN
    UPDATE public.content_pipeline_stages SET label=s->>'label',color=s->>'color',position=pos,is_terminal=(s->>'is_terminal')::boolean,hide_in_portal=(s->>'hide_in_portal')::boolean,enables_approval_link=(s->>'enables_approval_link')::boolean,sla_hours=(s->>'sla_hours')::int,sla_days=null WHERE id=old.id;
   ELSE
    INSERT INTO public.content_pipeline_stages(pipeline_id,key,label,color,position,is_terminal,hide_in_portal,enables_approval_link,sla_hours) VALUES(pipe,s->>'key',s->>'label',s->>'color',pos,(s->>'is_terminal')::boolean,(s->>'hide_in_portal')::boolean,(s->>'enables_approval_link')::boolean,(s->>'sla_hours')::int);
   END IF;
   pos:=pos+1024;
  END LOOP;
  FOR old IN SELECT * FROM public.content_pipeline_stages x WHERE pipeline_id=pipe AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(_stages) t WHERE t->>'key'=x.key) LOOP
   SELECT id INTO dest FROM public.content_pipeline_stages WHERE pipeline_id=pipe AND key=_mapping->>old.id::text;
   IF EXISTS(SELECT 1 FROM public.posts WHERE stage_id=old.id) AND dest IS NULL THEN RAISE EXCEPTION 'production_destination_required'; END IF;
   INSERT INTO public.production_stage_post_snapshots(operation_id,brand_id,post_id,pipeline_id,previous_stage_key,previous_stage_label,new_stage_key)
    SELECT _operation,_brand,x.id,pipe,old.key,old.label,_mapping->>old.id::text FROM public.posts x WHERE x.stage_id=old.id;
   UPDATE public.posts SET stage_id=dest,stage_entered_at=now() WHERE stage_id=old.id;
   GET DIAGNOSTICS affected=ROW_COUNT; moved:=moved+affected;
   DELETE FROM public.content_pipeline_stages WHERE id=old.id;
  END LOOP;
  UPDATE public.content_pipelines SET follows_brand_default=true WHERE id=pipe;
  applied:=applied+1;
 END LOOP;
 result:=jsonb_build_object('clients',applied,'movedPosts',moved);
 INSERT INTO public.production_stage_applications(id,brand_id,actor_id,request,result) VALUES(_operation,_brand,auth.uid(),request,result);
 RETURN result;
END; $$;
REVOKE ALL ON FUNCTION public.production_stages_apply(uuid,jsonb,boolean,jsonb,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.production_stages_apply(uuid,jsonb,boolean,jsonb,text,uuid) TO authenticated,service_role;

CREATE OR REPLACE FUNCTION public.production_pipeline_exception(_pipeline uuid,_exception boolean) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
BEGIN
 RAISE EXCEPTION 'production_stages_workspace_only';
END; $$;
REVOKE ALL ON FUNCTION public.production_pipeline_exception(uuid,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.production_pipeline_exception(uuid,boolean) TO authenticated,service_role;

-- Primary client boards are owned by the workspace standard: local stage edits are blocked outside the apply RPC.
DROP TRIGGER IF EXISTS production_stage_local_exception ON public.content_pipeline_stages;
CREATE OR REPLACE FUNCTION public.production_stage_workspace_guard() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE pipe public.content_pipelines;
BEGIN
 IF current_user IN ('postgres','service_role','supabase_admin') OR coalesce(current_setting('unitos.production_apply',true),'')='on' THEN
  IF TG_OP='DELETE' THEN RETURN OLD; END IF; RETURN NEW;
 END IF;
 SELECT * INTO pipe FROM public.content_pipelines WHERE id=CASE WHEN TG_OP='DELETE' THEN OLD.pipeline_id ELSE NEW.pipeline_id END;
 IF FOUND AND pipe.is_default AND EXISTS(SELECT 1 FROM public.production_stage_defaults d WHERE d.brand_id=pipe.brand_id)
    AND NOT (TG_OP='INSERT' AND pipe.created_at > now() - interval '5 minutes') THEN
  RAISE EXCEPTION 'production_stages_workspace_only';
 END IF;
 IF TG_OP='DELETE' THEN RETURN OLD; END IF; RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.production_stage_workspace_guard() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.production_stage_workspace_guard() TO service_role;
CREATE TRIGGER production_stage_workspace_guard BEFORE INSERT OR UPDATE OR DELETE ON public.content_pipeline_stages FOR EACH ROW EXECUTE FUNCTION public.production_stage_workspace_guard();

CREATE OR REPLACE FUNCTION public.production_new_client_pipeline() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE template jsonb; s jsonb; pipe uuid; pos int:=0;
BEGIN
 PERFORM pg_advisory_xact_lock(hashtextextended('production-stages:'||NEW.brand_id::text,0));
 SELECT stages INTO template FROM public.production_stage_defaults WHERE brand_id=NEW.brand_id;
 IF template IS NULL THEN RETURN NEW; END IF;
 PERFORM set_config('unitos.production_apply','on',true);
 INSERT INTO public.content_pipelines(brand_id,client_id,name,slug,is_default,created_by,follows_brand_default) VALUES(NEW.brand_id,NEW.id,'Pipeline principal','main',true,auth.uid(),true) RETURNING id INTO pipe;
 FOR s IN SELECT * FROM jsonb_array_elements(template) LOOP
  INSERT INTO public.content_pipeline_stages(pipeline_id,key,label,color,position,is_terminal,hide_in_portal,enables_approval_link,sla_hours) VALUES(pipe,s->>'key',s->>'label',s->>'color',pos,(s->>'is_terminal')::boolean,(s->>'hide_in_portal')::boolean,(s->>'enables_approval_link')::boolean,(s->>'sla_hours')::int); pos:=pos+1024;
 END LOOP;
 PERFORM set_config('unitos.production_apply','',true);
 RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.production_new_client_pipeline() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.production_new_client_pipeline() TO service_role;

-- ---------------------------------------------------------------------------
-- 20261015230551_79cfbfe8-317e-4945-9da1-3760f89a5d66.sql
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.ai_credential_audit (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL,
  provider text NOT NULL,
  target text NOT NULL,
  op text NOT NULL,
  masked_last4 text,
  connected_before boolean,
  connected_after boolean,
  actor_id uuid,
  source text NOT NULL DEFAULT 'unknown',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ai_credential_audit_brand_idx ON public.ai_credential_audit (brand_id, created_at DESC);
GRANT SELECT ON public.ai_credential_audit TO authenticated;
GRANT ALL ON public.ai_credential_audit TO service_role;
REVOKE ALL ON public.ai_credential_audit FROM anon;
ALTER TABLE public.ai_credential_audit ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "ai_credential_audit admin read" ON public.ai_credential_audit;
CREATE POLICY "ai_credential_audit admin read" ON public.ai_credential_audit FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()) OR (public.is_brand_member(brand_id, auth.uid()) AND public.app_access_role(auth.uid(), brand_id) IN ('admin','super_admin')));

CREATE OR REPLACE FUNCTION public.ai_credential_source() RETURNS text LANGUAGE sql STABLE SET search_path=public AS $$
  SELECT COALESCE(NULLIF(current_setting('app.credential_source', true), ''),
                  CASE WHEN auth.uid() IS NULL THEN 'system' ELSE 'app' END)
$$;

CREATE OR REPLACE FUNCTION public.ai_credential_audit_keys() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE r record; v_op text;
BEGIN
  IF TG_OP = 'DELETE' THEN r := OLD; v_op := 'removed';
  ELSIF TG_OP = 'INSERT' THEN r := NEW; v_op := 'added';
  ELSE r := NEW; IF NEW.ciphertext IS NOT DISTINCT FROM OLD.ciphertext THEN RETURN NEW; END IF; v_op := 'replaced';
  END IF;
  INSERT INTO public.ai_credential_audit (brand_id, provider, target, op, masked_last4, actor_id, source)
  VALUES (r.brand_id, r.provider, 'key', v_op, right(COALESCE(r.masked,''), 4), auth.uid(), public.ai_credential_source());
  RETURN COALESCE(NEW, OLD);
END $$;
REVOKE ALL ON FUNCTION public.ai_credential_audit_keys() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS ai_credential_audit_keys ON public.brand_api_credentials;
CREATE TRIGGER ai_credential_audit_keys AFTER INSERT OR UPDATE OR DELETE ON public.brand_api_credentials
  FOR EACH ROW EXECUTE FUNCTION public.ai_credential_audit_keys();

CREATE OR REPLACE FUNCTION public.ai_credential_audit_panel() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE p text; o jsonb; n jsonb; v_op text;
BEGIN
  FOR p IN SELECT DISTINCT k FROM (
      SELECT jsonb_object_keys(COALESCE(CASE WHEN TG_OP='UPDATE' THEN OLD.providers END, '{}'::jsonb)) k
      UNION SELECT jsonb_object_keys(COALESCE(NEW.providers, '{}'::jsonb))) s
  LOOP
    o := CASE WHEN TG_OP='UPDATE' THEN OLD.providers -> p END;
    n := NEW.providers -> p;
    IF o IS NULL AND n IS NOT NULL THEN v_op := 'panel_added';
    ELSIF o IS NOT NULL AND n IS NULL THEN v_op := 'panel_removed';
    ELSIF (o->>'connected') IS DISTINCT FROM (n->>'connected') OR (o->>'masked') IS DISTINCT FROM (n->>'masked') THEN v_op := 'panel_changed';
    ELSE CONTINUE;
    END IF;
    INSERT INTO public.ai_credential_audit (brand_id, provider, target, op, masked_last4, connected_before, connected_after, actor_id, source)
    VALUES (NEW.brand_id, p, 'panel', v_op, right(COALESCE(n->>'masked', o->>'masked', ''), 4),
            (o->>'connected')::boolean, (n->>'connected')::boolean, auth.uid(), public.ai_credential_source());
  END LOOP;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.ai_credential_audit_panel() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS ai_credential_audit_panel ON public.brand_connections;
CREATE TRIGGER ai_credential_audit_panel AFTER INSERT OR UPDATE OF providers ON public.brand_connections
  FOR EACH ROW EXECUTE FUNCTION public.ai_credential_audit_panel();

-- Escrita atômica por provedor (sem regravar a lista inteira).
CREATE OR REPLACE FUNCTION public.set_provider_connection(_brand_id uuid, _provider text, _patch jsonb, _source text DEFAULT 'app', _fallback text DEFAULT NULL, _set_fallback boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $$
DECLARE result jsonb;
BEGIN
  IF _provider NOT IN ('openai','anthropic','gemini','groq') THEN RAISE EXCEPTION 'invalid_provider'; END IF;
  PERFORM set_config('app.credential_source', COALESCE(_source,'app'), true);
  INSERT INTO public.brand_connections (brand_id, providers) VALUES (_brand_id, jsonb_build_object(_provider, _patch))
  ON CONFLICT (brand_id) DO UPDATE
    SET providers = COALESCE(public.brand_connections.providers, '{}'::jsonb)
        || jsonb_build_object(_provider, COALESCE(public.brand_connections.providers -> _provider, '{}'::jsonb) || _patch)
  RETURNING providers -> _provider INTO result;
  IF _set_fallback THEN
    UPDATE public.brand_connections SET text_fallback_provider = _fallback WHERE brand_id = _brand_id;
  END IF;
  RETURN result;
END $$;

CREATE OR REPLACE FUNCTION public.remove_provider_connection(_brand_id uuid, _provider text, _source text DEFAULT 'app')
RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $$
BEGIN
  IF _provider NOT IN ('openai','anthropic','gemini','groq') THEN RAISE EXCEPTION 'invalid_provider'; END IF;
  PERFORM set_config('app.credential_source', COALESCE(_source,'app'), true);
  DELETE FROM public.brand_api_credentials WHERE brand_id = _brand_id AND provider = _provider;
  UPDATE public.brand_connections
     SET providers = COALESCE(providers, '{}'::jsonb) - _provider,
         text_fallback_provider = CASE WHEN _provider = 'groq' THEN NULL ELSE text_fallback_provider END
   WHERE brand_id = _brand_id;
END $$;
REVOKE ALL ON FUNCTION public.set_provider_connection(uuid,text,jsonb,text,text,boolean) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.remove_provider_connection(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_provider_connection(uuid,text,jsonb,text,text,boolean) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.remove_provider_connection(uuid,text,text) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.ai_credential_source() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ai_credential_source() TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 20261015233754_bc5d084d-5080-4909-a36d-a3b497729769.sql
-- ---------------------------------------------------------------------------
REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON public.ai_credential_audit FROM authenticated;
REVOKE ALL ON public.ai_credential_audit FROM anon;
GRANT SELECT ON public.ai_credential_audit TO authenticated;
GRANT ALL ON public.ai_credential_audit TO service_role;

-- ---------------------------------------------------------------------------
-- 20261016173737_5e9a4b44-7e01-436f-95f4-3cc15dd11dcb.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.check_ai_usage_budget(_brand_id uuid, _client_id uuid, _user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  period_start timestamptz := date_trunc('month', now());
  brand_limit numeric := NULL;  brand_hard boolean := false;
  client_limit numeric := NULL; client_hard boolean := false;
  user_limit numeric := NULL;   user_hard boolean := false;
  brand_spent numeric := 0; client_spent numeric := 0; user_spent numeric := 0;
BEGIN
  IF auth.uid() IS NOT NULL
     AND NOT public.is_super_admin(auth.uid())
     AND NOT public.is_brand_member(_brand_id, auth.uid()) THEN
    RAISE EXCEPTION 'forbidden' USING ERRCODE = '42501';
  END IF;

  SELECT l.limit_usd, COALESCE(l.hard_stop,false) INTO brand_limit, brand_hard
    FROM public.ai_usage_limits l WHERE l.brand_id = _brand_id AND l.scope = 'brand' LIMIT 1;
  brand_hard := COALESCE(brand_hard,false);
  SELECT COALESCE(SUM(cost_usd),0) INTO brand_spent FROM public.brand_ai_usage
    WHERE brand_id = _brand_id AND created_at >= period_start;

  IF _client_id IS NOT NULL THEN
    SELECT l.limit_usd, COALESCE(l.hard_stop,false) INTO client_limit, client_hard
      FROM public.ai_usage_limits l
     WHERE l.brand_id = _brand_id AND l.scope = 'client' AND l.client_id = _client_id LIMIT 1;
    client_hard := COALESCE(client_hard,false);
    SELECT COALESCE(SUM(cost_usd),0) INTO client_spent FROM public.brand_ai_usage
      WHERE brand_id = _brand_id AND client_id = _client_id AND created_at >= period_start;
  END IF;

  IF _user_id IS NOT NULL THEN
    SELECT l.limit_usd, COALESCE(l.hard_stop,false) INTO user_limit, user_hard
      FROM public.ai_usage_limits l
     WHERE l.brand_id = _brand_id AND l.scope = 'user' AND l.user_id = _user_id
       AND (l.client_id IS NULL OR l.client_id = _client_id)
     ORDER BY (l.client_id IS NOT NULL) DESC LIMIT 1;
    user_hard := COALESCE(user_hard,false);
    SELECT COALESCE(SUM(cost_usd),0) INTO user_spent FROM public.brand_ai_usage
      WHERE brand_id = _brand_id AND actor_id = _user_id AND created_at >= period_start;
  END IF;

  IF user_limit IS NOT NULL AND user_hard AND user_spent >= user_limit THEN
    RETURN jsonb_build_object('allowed', false, 'blocked_by','user', 'spent_usd', user_spent, 'limit_usd', user_limit);
  END IF;
  IF client_limit IS NOT NULL AND client_hard AND client_spent >= client_limit THEN
    RETURN jsonb_build_object('allowed', false, 'blocked_by','client', 'spent_usd', client_spent, 'limit_usd', client_limit);
  END IF;
  IF brand_limit IS NOT NULL AND brand_hard AND brand_spent >= brand_limit THEN
    RETURN jsonb_build_object('allowed', false, 'blocked_by','brand', 'spent_usd', brand_spent, 'limit_usd', brand_limit);
  END IF;

  RETURN jsonb_build_object('allowed', true,
    'brand', jsonb_build_object('spent', brand_spent, 'limit', brand_limit),
    'client', jsonb_build_object('spent', client_spent, 'limit', client_limit),
    'user', jsonb_build_object('spent', user_spent, 'limit', user_limit));
END; $function$;

REVOKE ALL ON FUNCTION public.check_ai_usage_budget(uuid, uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.check_ai_usage_budget(uuid, uuid, uuid) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 20261026171610_e0add24d-84d7-4d8d-b95d-7186ce18b492.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_provider_connection(_brand_id uuid, _provider text, _patch jsonb, _source text DEFAULT 'app', _fallback text DEFAULT NULL, _set_fallback boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $$
DECLARE result jsonb; old_primary text;
BEGIN
  IF _provider NOT IN ('openai','anthropic','gemini','groq') THEN RAISE EXCEPTION 'invalid_provider'; END IF;
  PERFORM set_config('app.credential_source', COALESCE(_source,'app'), true);
  INSERT INTO public.brand_connections (brand_id, providers) VALUES (_brand_id, jsonb_build_object(_provider, _patch))
  ON CONFLICT (brand_id) DO UPDATE
    SET providers = COALESCE(public.brand_connections.providers, '{}'::jsonb)
        || jsonb_build_object(_provider, COALESCE(public.brand_connections.providers -> _provider, '{}'::jsonb) || _patch)
  RETURNING providers -> _provider INTO result;
  IF _set_fallback THEN
    UPDATE public.brand_connections SET text_fallback_provider = _fallback WHERE brand_id = _brand_id;
  END IF;
  -- Principal automático: chave nova e aceita de OpenAI/Anthropic/Gemini vira o principal.
  IF _source = 'connections.save' AND _provider IN ('openai','anthropic','gemini')
     AND COALESCE((result->>'connected')::boolean, false) AND COALESCE(result->>'verified','') <> 'invalid' THEN
    SELECT text_provider INTO old_primary FROM public.brand_connections WHERE brand_id = _brand_id;
    IF old_primary IS DISTINCT FROM _provider THEN
      UPDATE public.brand_connections SET text_provider = _provider WHERE brand_id = _brand_id;
      INSERT INTO public.ai_credential_audit (brand_id, provider, target, op, actor_id, source)
      VALUES (_brand_id, _provider, 'primary', 'primary_changed', auth.uid(), COALESCE(_source,'app') || ' (antes: ' || COALESCE(old_primary,'nenhum') || ')');
    END IF;
  END IF;
  RETURN result;
END $$;

CREATE OR REPLACE FUNCTION public.remove_provider_connection(_brand_id uuid, _provider text, _source text DEFAULT 'app')
RETURNS void LANGUAGE plpgsql SECURITY INVOKER SET search_path=public AS $$
DECLARE cur_primary text; next_primary text;
BEGIN
  IF _provider NOT IN ('openai','anthropic','gemini','groq') THEN RAISE EXCEPTION 'invalid_provider'; END IF;
  PERFORM set_config('app.credential_source', COALESCE(_source,'app'), true);
  DELETE FROM public.brand_api_credentials WHERE brand_id = _brand_id AND provider = _provider;
  UPDATE public.brand_connections
     SET providers = COALESCE(providers, '{}'::jsonb) - _provider,
         text_fallback_provider = CASE WHEN _provider = 'groq' THEN NULL ELSE text_fallback_provider END
   WHERE brand_id = _brand_id
  RETURNING text_provider INTO cur_primary;
  IF cur_primary = _provider THEN
    SELECT p INTO next_primary FROM unnest(ARRAY['gemini','openai','anthropic']) WITH ORDINALITY AS t(p, ord)
     JOIN public.brand_connections bc ON bc.brand_id = _brand_id
     WHERE p <> _provider
       AND COALESCE((bc.providers -> p ->> 'connected')::boolean, false)
       AND COALESCE(bc.providers -> p ->> 'verified','') <> 'invalid'
       AND EXISTS (SELECT 1 FROM public.brand_api_credentials c WHERE c.brand_id = _brand_id AND c.provider = p)
     ORDER BY ord LIMIT 1;
    IF next_primary IS NOT NULL THEN
      UPDATE public.brand_connections SET text_provider = next_primary WHERE brand_id = _brand_id;
      INSERT INTO public.ai_credential_audit (brand_id, provider, target, op, actor_id, source)
      VALUES (_brand_id, next_primary, 'primary', 'primary_changed', auth.uid(), COALESCE(_source,'app') || ' (antes: ' || _provider || ')');
    END IF;
  END IF;
END $$;
REVOKE ALL ON FUNCTION public.set_provider_connection(uuid,text,jsonb,text,text,boolean) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.remove_provider_connection(uuid,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_provider_connection(uuid,text,jsonb,text,text,boolean) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.remove_provider_connection(uuid,text,text) TO authenticated, service_role;

-- Ajuste de instalações existentes: principal sem chave e exatamente um principal válido.
WITH cand AS (
  SELECT bc.brand_id, array_agg(p) ps
    FROM public.brand_connections bc CROSS JOIN unnest(ARRAY['openai','anthropic','gemini']) p
   WHERE COALESCE((bc.providers -> p ->> 'connected')::boolean, false)
     AND COALESCE(bc.providers -> p ->> 'verified','') <> 'invalid'
     AND EXISTS (SELECT 1 FROM public.brand_api_credentials c WHERE c.brand_id = bc.brand_id AND c.provider = p)
   GROUP BY bc.brand_id
), fix AS (
  UPDATE public.brand_connections bc SET text_provider = cand.ps[1]
    FROM cand
   WHERE bc.brand_id = cand.brand_id AND array_length(cand.ps,1) = 1
     AND NOT (bc.text_provider = ANY(cand.ps))
  RETURNING bc.brand_id, bc.text_provider
)
INSERT INTO public.ai_credential_audit (brand_id, provider, target, op, source)
SELECT brand_id, text_provider, 'primary', 'primary_changed', 'migration.auto_primary' FROM fix;

-- ---------------------------------------------------------------------------
-- 20261111143724_76b6c429-90f5-4697-9441-0bd76063cdc8.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.reorder_job_tasks(p_job_id uuid, p_ordered_ids uuid[])
RETURNS integer
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  v_expected int;
  v_given int;
  v_updated int;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not_authenticated'; END IF;
  v_given := coalesce(array_length(p_ordered_ids, 1), 0);
  IF v_given <> (SELECT count(DISTINCT x) FROM unnest(p_ordered_ids) x) THEN
    RAISE EXCEPTION 'reorder_duplicate_ids';
  END IF;
  SELECT count(*) INTO v_expected FROM public.tasks WHERE job_id = p_job_id;
  IF v_expected <> v_given OR EXISTS (
    SELECT 1 FROM unnest(p_ordered_ids) x
    WHERE NOT EXISTS (SELECT 1 FROM public.tasks t WHERE t.id = x AND t.job_id = p_job_id)
  ) THEN
    RAISE EXCEPTION 'reorder_set_mismatch';
  END IF;
  UPDATE public.tasks t SET position = o.ord
  FROM unnest(p_ordered_ids) WITH ORDINALITY AS o(id, ord)
  WHERE t.id = o.id AND t.job_id = p_job_id AND t.position IS DISTINCT FROM o.ord;
  GET DIAGNOSTICS v_updated = ROW_COUNT;
  RETURN v_updated;
END;
$$;
REVOKE ALL ON FUNCTION public.reorder_job_tasks(uuid, uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reorder_job_tasks(uuid, uuid[]) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 20261116220823_93a4aab3-8fc9-4c1c-9348-e042404d0d38.sql
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.guard_client_policy_authority()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  _brand uuid;
  _role text;
BEGIN
  IF NEW.approval_policy IS DISTINCT FROM OLD.approval_policy
     OR NEW.scope_policy IS DISTINCT FROM OLD.scope_policy THEN
    IF auth.uid() IS NULL THEN
      RETURN NEW;
    END IF;
    -- brands não tem brand_id: ler via jsonb evita erro 42703 ao resolver o campo.
    IF TG_TABLE_NAME = 'brands' THEN
      _brand := NEW.id;
    ELSE
      _brand := (to_jsonb(NEW)->>'brand_id')::uuid;
    END IF;
    _role := public.app_access_role(auth.uid(), _brand);
    IF _role IS NULL OR _role NOT IN ('super_admin', 'admin') THEN
      RAISE EXCEPTION 'client_policy_forbidden';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.guard_client_policy_authority() FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 20261117213000_5a526be7-2687-402d-8465-fdcf7b2f15f3.sql
-- ---------------------------------------------------------------------------
-- Avisos em tempo real nas instalações: o pacote nunca publicou estas tabelas
-- (o baseline foi gerado sem publicação), então a tela não via a geração de
-- IA terminar, nem notificações, tarefas e aprovações novas. Idempotente e
-- restrito às tabelas que o MASTER já publica; o Realtime respeita RLS.
DO $$
DECLARE
  _t text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    RETURN;
  END IF;
  FOREACH _t IN ARRAY ARRAY[
    'ai_jobs', 'notifications', 'tasks', 'post_approvals', 'posts',
    'messages', 'message_threads', 'chat_messages', 'chat_conversations',
    'activity_events', 'card_approval_events'
  ] LOOP
    IF to_regclass('public.' || _t) IS NOT NULL AND NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
       WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = _t
    ) THEN
      EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', _t);
    END IF;
  END LOOP;
END;
$$;

-- ---------------------------------------------------------------------------
-- 20261117220857_f8433317-a7c1-48dc-924b-2a4e4da5b1d4.sql
-- ---------------------------------------------------------------------------
-- Fechamento de leitura ampla (varredura de segurança):
-- * brain_retention_config: só Super Admin lê (jobs usam funções SECURITY DEFINER).
-- * installation: deixa de ser legível por qualquer visitante; o app lê via service_role.
-- * avatars: cada pessoa lê apenas a própria pasta; quem vê a foto usa a URL assinada.
DROP POLICY IF EXISTS "brain_retention_config read by any authenticated" ON public.brain_retention_config;
DROP POLICY IF EXISTS brain_retention_config_select_super_admin ON public.brain_retention_config;
CREATE POLICY brain_retention_config_select_super_admin ON public.brain_retention_config
  FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()));

DROP POLICY IF EXISTS installation_select_public ON public.installation;
DROP POLICY IF EXISTS installation_select_super_admin ON public.installation;
CREATE POLICY installation_select_super_admin ON public.installation
  FOR SELECT TO authenticated
  USING (public.is_super_admin(auth.uid()));

DROP POLICY IF EXISTS avatars_auth_read ON storage.objects;
DROP POLICY IF EXISTS avatars_owner_read ON storage.objects;
CREATE POLICY avatars_owner_read ON storage.objects
  FOR SELECT TO authenticated
  USING (bucket_id = 'avatars' AND (auth.uid())::text = (storage.foldername(name))[1]);

-- ---------------------------------------------------------------------------
-- 20261123115103_26610864-1f6e-4381-aa78-5d503118a842.sql
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.client_access_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_id uuid NOT NULL REFERENCES public.brands(id) ON DELETE CASCADE,
  client_id uuid NOT NULL REFERENCES public.clients(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  task_id uuid NULL,
  requested_by uuid NOT NULL,
  status text NOT NULL DEFAULT 'pending',
  resolved_by uuid NULL,
  resolved_at timestamptz NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS client_access_requests_pending_uq
  ON public.client_access_requests (client_id, user_id) WHERE status = 'pending';
CREATE INDEX IF NOT EXISTS client_access_requests_brand_idx ON public.client_access_requests (brand_id, status);

REVOKE ALL ON public.client_access_requests FROM anon;
REVOKE INSERT, UPDATE, DELETE ON public.client_access_requests FROM authenticated;
GRANT SELECT ON public.client_access_requests TO authenticated;
GRANT ALL ON public.client_access_requests TO service_role;
ALTER TABLE public.client_access_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "client_access_requests_read" ON public.client_access_requests;
CREATE POLICY "client_access_requests_read" ON public.client_access_requests
  FOR SELECT TO authenticated
  USING (
    requested_by = auth.uid() OR user_id = auth.uid()
    OR public.app_access_role(auth.uid(), brand_id) IN ('super_admin','admin')
    OR (public.app_access_role(auth.uid(), brand_id) = 'manager' AND public.can_access_client(client_id, auth.uid()))
  );

DROP TRIGGER IF EXISTS client_access_requests_touch ON public.client_access_requests;
CREATE OR REPLACE FUNCTION public.client_access_requests_touch()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN NEW.updated_at := now(); RETURN NEW; END $$;
CREATE TRIGGER client_access_requests_touch BEFORE UPDATE ON public.client_access_requests
  FOR EACH ROW EXECUTE FUNCTION public.client_access_requests_touch();

-- Quem pode liberar: Super Admin/Owner/Admin para qualquer membro interno;
-- Manager somente para User e somente em clientes que ele acessa.
CREATE OR REPLACE FUNCTION public.can_grant_client_access(_client_id uuid, _user_id uuid)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_brand uuid; v_actor text; v_target text;
BEGIN
  IF auth.uid() IS NULL OR _client_id IS NULL OR _user_id IS NULL THEN RETURN false; END IF;
  SELECT brand_id INTO v_brand FROM public.clients WHERE id = _client_id;
  IF v_brand IS NULL THEN RETURN false; END IF;
  v_actor := public.app_access_role(auth.uid(), v_brand);
  v_target := public.app_access_role(_user_id, v_brand);
  IF v_target IS NULL OR v_target IN ('client','super_admin') THEN RETURN false; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.brand_members WHERE brand_id = v_brand AND user_id = _user_id AND is_active) THEN
    RETURN false;
  END IF;
  IF v_actor IN ('super_admin','admin') THEN RETURN true; END IF;
  IF v_actor = 'manager' AND v_target = 'user' AND public.can_access_client(_client_id, auth.uid()) THEN RETURN true; END IF;
  RETURN false;
END $$;

CREATE OR REPLACE FUNCTION public.grant_client_access(_client_id uuid, _user_id uuid, _task_id uuid DEFAULT NULL)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_brand uuid; v_role text;
BEGIN
  IF NOT public.can_grant_client_access(_client_id, _user_id) THEN
    RAISE EXCEPTION 'Você não pode liberar o acesso desta pessoa a este cliente.' USING ERRCODE = '42501';
  END IF;
  SELECT brand_id INTO v_brand FROM public.clients WHERE id = _client_id;
  SELECT role INTO v_role FROM public.brand_members WHERE brand_id = v_brand AND user_id = _user_id AND is_active LIMIT 1;
  INSERT INTO public.client_members (brand_id, client_id, user_id, role, created_by)
  VALUES (v_brand, _client_id, _user_id, COALESCE(v_role, 'user'), auth.uid())
  ON CONFLICT (client_id, user_id) DO NOTHING;
  -- resolve pedido pendente ou registra liberação direta (trilha de auditoria)
  UPDATE public.client_access_requests SET status = 'approved', resolved_by = auth.uid(), resolved_at = now()
   WHERE client_id = _client_id AND user_id = _user_id AND status = 'pending';
  IF NOT FOUND THEN
    INSERT INTO public.client_access_requests (brand_id, client_id, user_id, task_id, requested_by, status, resolved_by, resolved_at)
    VALUES (v_brand, _client_id, _user_id, _task_id, auth.uid(), 'granted', auth.uid(), now());
  END IF;
  RETURN true;
END $$;

CREATE OR REPLACE FUNCTION public.request_client_access(_client_id uuid, _user_id uuid, _task_id uuid DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_brand uuid; v_id uuid; v_client text; v_name text; v_req text;
BEGIN
  SELECT brand_id, name INTO v_brand, v_client FROM public.clients WHERE id = _client_id;
  IF v_brand IS NULL OR auth.uid() IS NULL
     OR public.app_access_role(auth.uid(), v_brand) NOT IN ('super_admin','admin','manager','user')
     OR NOT public.can_access_client(_client_id, auth.uid()) THEN
    RAISE EXCEPTION 'Você não tem acesso a este cliente.' USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.brand_members WHERE brand_id = v_brand AND user_id = _user_id AND is_active) THEN
    RAISE EXCEPTION 'Escolha um membro deste workspace.' USING ERRCODE = '22023';
  END IF;
  IF _task_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.tasks WHERE id = _task_id AND client_id = _client_id) THEN
    _task_id := NULL;
  END IF;
  SELECT id INTO v_id FROM public.client_access_requests WHERE client_id = _client_id AND user_id = _user_id AND status = 'pending';
  IF v_id IS NOT NULL THEN RETURN v_id; END IF;
  INSERT INTO public.client_access_requests (brand_id, client_id, user_id, task_id, requested_by)
  VALUES (v_brand, _client_id, _user_id, _task_id, auth.uid()) RETURNING id INTO v_id;
  SELECT COALESCE(full_name, email) INTO v_name FROM public.user_profiles WHERE id = _user_id;
  SELECT COALESCE(full_name, email) INTO v_req FROM public.user_profiles WHERE id = auth.uid();
  INSERT INTO public.notifications (user_id, brand_id, kind, title, body, href, payload, dedupe_key)
  SELECT bm.user_id, v_brand, 'system',
         'Pedido de acesso a cliente',
         COALESCE(v_req,'Alguém') || ' pediu acesso de ' || COALESCE(v_name,'uma pessoa') || ' ao cliente ' || COALESCE(v_client,''),
         '/customers/' || _client_id || '?tab=trabalho',
         jsonb_build_object('client_access_request_id', v_id),
         'client_access_request:' || v_id || ':' || bm.user_id
    FROM public.brand_members bm
   WHERE bm.brand_id = v_brand AND bm.is_active AND bm.user_id <> auth.uid()
     AND (bm.role IN ('owner','admin')
          OR (bm.role = 'manager' AND public.can_access_client(_client_id, bm.user_id)
              AND public.app_access_role(_user_id, v_brand) = 'user'))
  ON CONFLICT DO NOTHING;
  RETURN v_id;
END $$;

CREATE OR REPLACE FUNCTION public.resolve_client_access_request(_request_id uuid, _approve boolean)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE r public.client_access_requests%ROWTYPE;
BEGIN
  SELECT * INTO r FROM public.client_access_requests WHERE id = _request_id FOR UPDATE;
  IF r.id IS NULL OR r.status <> 'pending' THEN RETURN false; END IF;
  IF NOT public.can_grant_client_access(r.client_id, r.user_id) THEN
    RAISE EXCEPTION 'Você não pode decidir este pedido.' USING ERRCODE = '42501';
  END IF;
  IF NOT _approve THEN
    UPDATE public.client_access_requests SET status = 'rejected', resolved_by = auth.uid(), resolved_at = now() WHERE id = r.id;
    RETURN true;
  END IF;
  PERFORM public.grant_client_access(r.client_id, r.user_id, r.task_id);
  IF r.task_id IS NOT NULL THEN
    UPDATE public.tasks SET assignee_id = r.user_id WHERE id = r.task_id AND assignee_id IS NULL;
  END IF;
  RETURN true;
END $$;

REVOKE ALL ON FUNCTION public.can_grant_client_access(uuid,uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.grant_client_access(uuid,uuid,uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.request_client_access(uuid,uuid,uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.resolve_client_access_request(uuid,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_grant_client_access(uuid,uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.grant_client_access(uuid,uuid,uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.request_client_access(uuid,uuid,uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.resolve_client_access_request(uuid,boolean) TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 20261123165435_f1b6d249-b013-4def-8e86-7115c8ab98b8.sql
-- ---------------------------------------------------------------------------
-- 1) Colunas
ALTER TABLE public.brand_members ADD COLUMN IF NOT EXISTS all_clients boolean NOT NULL DEFAULT false;
ALTER TABLE public.brand_invites ADD COLUMN IF NOT EXISTS all_clients boolean NOT NULL DEFAULT false;
ALTER TABLE public.brand_invites ADD COLUMN IF NOT EXISTS client_ids uuid[] NOT NULL DEFAULT '{}'::uuid[];

-- 2) Guard: all_clients só muda por função SECURITY DEFINER (nunca via Data API direto)
CREATE OR REPLACE FUNCTION public.guard_brand_member_all_clients()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  IF current_user IN ('authenticated', 'anon') THEN
    IF TG_OP = 'INSERT' AND NEW.all_clients THEN
      RAISE EXCEPTION 'Use a liberação de clientes da Equipe para "Todos os clientes".' USING ERRCODE = '42501';
    END IF;
    IF TG_OP = 'UPDATE' AND NEW.all_clients IS DISTINCT FROM OLD.all_clients THEN
      RAISE EXCEPTION 'Use a liberação de clientes da Equipe para "Todos os clientes".' USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_guard_brand_member_all_clients ON public.brand_members;
CREATE TRIGGER trg_guard_brand_member_all_clients
  BEFORE INSERT OR UPDATE OF all_clients ON public.brand_members
  FOR EACH ROW EXECUTE FUNCTION public.guard_brand_member_all_clients();

-- 3) Regra canônica de acesso: Manager/User com all_clients veem todo o workspace
CREATE OR REPLACE FUNCTION public.can_access_client_row(_client_id uuid, _brand_id uuid, _owner_user_id uuid, _user_id uuid)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE
  v_role text;
  v_all boolean;
BEGIN
  IF _user_id IS NULL OR _brand_id IS NULL THEN RETURN false; END IF;
  IF public.is_super_admin(_user_id) THEN RETURN true; END IF;

  -- Escopo INTERNO apenas. Portal (client_members.role='portal_client') não entra aqui.
  SELECT bool_or(all_clients) INTO v_all FROM public.brand_members
   WHERE brand_id = _brand_id AND user_id = _user_id AND is_active;
  IF v_all IS NULL THEN RETURN false; END IF;

  v_role := public.app_access_role(_user_id, _brand_id);
  IF v_role = 'admin' THEN RETURN true; END IF;

  -- MANAGER e USER: clientes atribuídos ou "Todos os clientes" (inclui futuros).
  IF v_role IN ('manager', 'user') THEN
    IF v_all THEN RETURN true; END IF;
    IF _owner_user_id IS NOT NULL AND _owner_user_id = _user_id THEN RETURN true; END IF;
    RETURN public.is_client_assigned(_user_id, _client_id);
  END IF;
  RETURN false;
END;
$function$;

-- 4) Núcleo: aplica o conjunto de clientes de um membro com ator explícito
CREATE OR REPLACE FUNCTION public._apply_member_clients(
  _actor uuid, _brand_id uuid, _user_id uuid, _all boolean, _client_ids uuid[]
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_actor text; v_target text; v_target_role text; v_before boolean; v_actor_all boolean;
  v_allowed uuid[]; v_wanted uuid[]; v_current uuid[]; v_final uuid[];
  v_add uuid[]; v_remove uuid[]; v_flag boolean; v_outside uuid[];
BEGIN
  IF _actor IS NULL OR _brand_id IS NULL OR _user_id IS NULL THEN
    RAISE EXCEPTION 'Dados incompletos para liberar clientes.' USING ERRCODE = '22023';
  END IF;
  v_actor := public.app_access_role(_actor, _brand_id);
  IF v_actor IS NULL OR v_actor NOT IN ('super_admin','admin','manager') THEN
    RAISE EXCEPTION 'Você não pode liberar clientes para membros deste workspace.' USING ERRCODE = '42501';
  END IF;
  IF _actor = _user_id AND v_actor <> 'super_admin' THEN
    RAISE EXCEPTION 'Você não pode alterar os próprios clientes.' USING ERRCODE = '42501';
  END IF;

  SELECT role::text, all_clients INTO v_target_role, v_before FROM public.brand_members
   WHERE brand_id = _brand_id AND user_id = _user_id AND is_active;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Escolha um membro ativo deste workspace.' USING ERRCODE = '22023';
  END IF;
  v_target := public.app_access_role(_user_id, _brand_id);
  IF v_target NOT IN ('manager','user') THEN
    RAISE EXCEPTION 'Owner e Admin já veem todos os clientes do workspace.' USING ERRCODE = '22023';
  END IF;
  IF v_actor = 'manager' AND v_target <> 'user' THEN
    RAISE EXCEPTION 'Manager só libera clientes para membros User.' USING ERRCODE = '42501';
  END IF;

  v_actor_all := v_actor IN ('super_admin','admin') OR EXISTS (
    SELECT 1 FROM public.brand_members WHERE brand_id = _brand_id AND user_id = _actor AND is_active AND all_clients);

  SELECT COALESCE(array_agg(c.id), '{}') INTO v_allowed FROM public.clients c
   WHERE c.brand_id = _brand_id AND (v_actor_all OR public.can_access_client(c.id, _actor));

  v_wanted := COALESCE((SELECT array_agg(DISTINCT x) FROM unnest(COALESCE(_client_ids,'{}')) x), '{}');
  SELECT COALESCE(array_agg(x), '{}') INTO v_outside FROM unnest(v_wanted) x WHERE NOT (x = ANY(v_allowed));
  IF cardinality(v_outside) > 0 THEN
    RAISE EXCEPTION 'Há clientes que você não pode liberar para esta pessoa.' USING ERRCODE = '42501';
  END IF;

  IF NOT v_actor_all AND v_before AND NOT COALESCE(_all, false) THEN
    RAISE EXCEPTION 'Somente Owner/Admin podem retirar "Todos os clientes".' USING ERRCODE = '42501';
  END IF;

  SELECT COALESCE(array_agg(client_id), '{}') INTO v_current FROM public.client_members
   WHERE brand_id = _brand_id AND user_id = _user_id AND role <> 'portal_client';

  IF COALESCE(_all, false) AND v_actor_all THEN
    v_flag := true;
    v_final := v_current;                       -- lista preservada para quando desligar
  ELSIF COALESCE(_all, false) THEN
    v_flag := COALESCE(v_before, false);        -- manager sem "todos": libera tudo o que acessa
    SELECT COALESCE(array_agg(DISTINCT x), '{}') INTO v_final
      FROM unnest(v_current || v_allowed) x;
  ELSE
    v_flag := false;
    -- vínculos fora do escopo do ator são preservados
    SELECT COALESCE(array_agg(DISTINCT x), '{}') INTO v_final FROM (
      SELECT x FROM unnest(v_current) x WHERE NOT (x = ANY(v_allowed))
      UNION SELECT x FROM unnest(v_wanted) x) s;
  END IF;

  SELECT COALESCE(array_agg(x), '{}') INTO v_add FROM unnest(v_final) x WHERE NOT (x = ANY(v_current));
  SELECT COALESCE(array_agg(x), '{}') INTO v_remove FROM unnest(v_current) x WHERE NOT (x = ANY(v_final));

  IF cardinality(v_remove) > 0 THEN
    DELETE FROM public.client_members
     WHERE brand_id = _brand_id AND user_id = _user_id AND role <> 'portal_client'
       AND client_id = ANY(v_remove);
  END IF;
  IF cardinality(v_add) > 0 THEN
    INSERT INTO public.client_members (brand_id, client_id, user_id, role, created_by)
    SELECT _brand_id, x, _user_id, v_target_role, _actor FROM unnest(v_add) x
    ON CONFLICT (client_id, user_id) DO NOTHING;
  END IF;
  IF v_flag IS DISTINCT FROM v_before THEN
    UPDATE public.brand_members SET all_clients = v_flag
     WHERE brand_id = _brand_id AND user_id = _user_id;
  END IF;

  IF cardinality(v_add) > 0 OR cardinality(v_remove) > 0 OR v_flag IS DISTINCT FROM v_before THEN
    INSERT INTO public.critical_action_events (actor_id, action_key, target_type, target_id, brand_id, impact)
    VALUES (_actor, 'member.clients', 'member', _user_id::text, _brand_id,
      jsonb_build_object('added', cardinality(v_add), 'removed', cardinality(v_remove),
                         'all_clients_before', v_before, 'all_clients', v_flag,
                         'added_ids', to_jsonb(v_add), 'removed_ids', to_jsonb(v_remove)));
  END IF;

  RETURN jsonb_build_object('added', cardinality(v_add), 'removed', cardinality(v_remove),
                            'allClients', v_flag, 'clientCount', cardinality(v_final));
END $$;

REVOKE ALL ON FUNCTION public._apply_member_clients(uuid, uuid, uuid, boolean, uuid[]) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public._apply_member_clients(uuid, uuid, uuid, boolean, uuid[]) TO service_role;

-- 5) Ação pública (ator = quem está logado)
CREATE OR REPLACE FUNCTION public.set_member_clients(
  _brand_id uuid, _user_id uuid, _all boolean, _client_ids uuid[]
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'not_authenticated' USING ERRCODE = '42501'; END IF;
  RETURN public._apply_member_clients(auth.uid(), _brand_id, _user_id, _all, _client_ids);
END $$;
REVOKE ALL ON FUNCTION public.set_member_clients(uuid, uuid, boolean, uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_member_clients(uuid, uuid, boolean, uuid[]) TO authenticated, service_role;

-- 6) Aceite de convite aplica os clientes escolhidos com a autoridade de quem convidou
CREATE OR REPLACE FUNCTION public.accept_brand_invite(_token text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_user_email text := lower(coalesce((auth.jwt() ->> 'email'), ''));
  v_invite public.brand_invites%ROWTYPE;
  v_err text;
BEGIN
  IF v_user_id IS NULL THEN RAISE EXCEPTION 'not_authenticated'; END IF;
  SELECT * INTO v_invite FROM public.brand_invites WHERE token = _token;
  IF NOT FOUND THEN RAISE EXCEPTION 'invite_not_found'; END IF;
  IF v_invite.revoked_at IS NOT NULL THEN RAISE EXCEPTION 'invite_revoked'; END IF;
  IF v_invite.accepted_at IS NOT NULL THEN RAISE EXCEPTION 'invite_already_accepted'; END IF;
  IF v_invite.expires_at < now() THEN RAISE EXCEPTION 'invite_expired'; END IF;
  IF lower(v_invite.email) <> v_user_email THEN RAISE EXCEPTION 'invite_email_mismatch'; END IF;
  IF v_invite.role NOT IN ('owner', 'admin', 'manager', 'user') THEN
    RAISE EXCEPTION 'invite_role_not_allowed';
  END IF;
  IF v_invite.invited_by = v_user_id AND NOT public.is_super_admin(v_user_id) THEN
    RAISE EXCEPTION 'invite_self_escalation';
  END IF;
  IF NOT public.can_invite_brand_role(
        v_invite.brand_id, v_invite.invited_by, v_invite.role, v_invite.email) THEN
    RAISE EXCEPTION 'invite_authority_invalid';
  END IF;

  INSERT INTO public.brand_members (brand_id, user_id, role, permissions)
  VALUES (v_invite.brand_id, v_user_id, v_invite.role, v_invite.permissions)
  ON CONFLICT (brand_id, user_id)
    DO UPDATE SET role = EXCLUDED.role, permissions = EXCLUDED.permissions;

  IF v_invite.role IN ('manager','user')
     AND (v_invite.all_clients OR cardinality(v_invite.client_ids) > 0) THEN
    BEGIN
      PERFORM public._apply_member_clients(v_invite.invited_by, v_invite.brand_id, v_user_id,
                                           v_invite.all_clients, v_invite.client_ids);
    EXCEPTION WHEN insufficient_privilege OR invalid_parameter_value THEN
      -- Autoridade de quem convidou mudou: a pessoa entra sem clientes (menor acesso) e fica registrado.
      GET STACKED DIAGNOSTICS v_err = MESSAGE_TEXT;
      INSERT INTO public.critical_action_events (actor_id, action_key, target_type, target_id, brand_id, result, error_message, impact)
      VALUES (v_invite.invited_by, 'member.clients', 'member', v_user_id::text, v_invite.brand_id, 'error', v_err,
              jsonb_build_object('source', 'invite_accept', 'invite_id', v_invite.id));
    END;
  END IF;

  UPDATE public.brand_invites SET accepted_at = now(), accepted_by = v_user_id WHERE id = v_invite.id;
  RETURN v_invite.brand_id;
END;
$function$;

-- ---------------------------------------------------------------------------
-- 20261204112930_80a74717-95e1-4a4b-98bb-d5a68cfd7fc8.sql
-- ---------------------------------------------------------------------------
-- lovable-cron-fallback-reviewed: wake-on-enqueue drain; job is created only when an email is pending and unscheduled after drain
-- 1) Cliente pessoa física/jurídica
ALTER TABLE public.clients ADD COLUMN IF NOT EXISTS person_type text NOT NULL DEFAULT 'pj';
ALTER TABLE public.clients ADD COLUMN IF NOT EXISTS cpf text;
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'clients_person_type_check') THEN
    ALTER TABLE public.clients ADD CONSTRAINT clients_person_type_check CHECK (person_type IN ('pj','pf'));
  END IF;
END $$;

-- 2) Aviso ao atribuir responsável na Tarefa do projeto
CREATE OR REPLACE FUNCTION public.notify_project_job_assigned()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.assignee_id IS NOT NULL
     AND NEW.assignee_id <> COALESCE(OLD.assignee_id, '00000000-0000-0000-0000-000000000000'::uuid)
     AND NEW.assignee_id <> COALESCE(auth.uid(), '00000000-0000-0000-0000-000000000000'::uuid)
     AND public.notification_prefs_allows(NEW.assignee_id, 'assignment')
  THEN
    INSERT INTO public.notifications (user_id, brand_id, kind, title, body, href, payload)
    VALUES (NEW.assignee_id, NEW.brand_id, 'assignment', 'Nova tarefa atribuída', NEW.name,
      '/projects/' || NEW.project_id::text || '?job=' || NEW.id::text,
      jsonb_build_object('source', 'project_job', 'job_id', NEW.id, 'project_id', NEW.project_id));
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS project_jobs_notify_assigned ON public.project_jobs;
CREATE TRIGGER project_jobs_notify_assigned
  AFTER INSERT OR UPDATE OF assignee_id ON public.project_jobs
  FOR EACH ROW EXECUTE FUNCTION public.notify_project_job_assigned();

-- 3) E-mail dos avisos (fila implícita: notifications.emailed_at)
ALTER TABLE public.notifications ADD COLUMN IF NOT EXISTS emailed_at timestamptz;
CREATE INDEX IF NOT EXISTS notifications_email_pending_idx
  ON public.notifications (created_at)
  WHERE emailed_at IS NULL AND kind IN ('assignment','mention','deadline');
-- Avisos antigos não disparam e-mail retroativo.
UPDATE public.notifications SET emailed_at = created_at
 WHERE emailed_at IS NULL AND kind IN ('assignment','mention','deadline');

CREATE OR REPLACE FUNCTION public.notification_email_drain_on()
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v_url text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN RETURN false; END IF;
  IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'notification-email-drain') THEN RETURN true; END IF;
  SELECT rtrim(app_url, '/') INTO v_url FROM public.installation LIMIT 1;
  IF v_url IS NULL OR public.cron_secret() IS NULL THEN RETURN false; END IF;
  PERFORM cron.schedule('notification-email-drain', '*/2 * * * *',
    format($fmt$select net.http_post(
        url := %L,
        headers := jsonb_build_object('Content-Type','application/json','x-cron-secret', public.cron_secret()),
        body := '{}'::jsonb);$fmt$, v_url || '/api/public/cron/notification-emails'));
  RETURN true;
EXCEPTION WHEN OTHERS THEN
  RETURN false; -- nunca bloquear a criação do aviso
END $$;

CREATE OR REPLACE FUNCTION public.notification_email_drain_off()
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.notifications
              WHERE emailed_at IS NULL AND kind IN ('assignment','mention','deadline')
                AND created_at > now() - interval '1 day') THEN
    RETURN false;
  END IF;
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron')
     AND EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'notification-email-drain') THEN
    PERFORM cron.unschedule('notification-email-drain');
  END IF;
  RETURN true;
END $$;

CREATE OR REPLACE FUNCTION public.notifications_email_enqueue()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.kind IN ('assignment','mention','deadline') AND NEW.emailed_at IS NULL THEN
    PERFORM public.notification_email_drain_on();
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS notifications_email_enqueue ON public.notifications;
CREATE TRIGGER notifications_email_enqueue
  AFTER INSERT ON public.notifications
  FOR EACH ROW EXECUTE FUNCTION public.notifications_email_enqueue();

REVOKE ALL ON FUNCTION public.notification_email_drain_on() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.notification_email_drain_off() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.notification_email_drain_on() TO service_role;
GRANT EXECUTE ON FUNCTION public.notification_email_drain_off() TO service_role;
REVOKE ALL ON FUNCTION public.notify_project_job_assigned() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.notifications_email_enqueue() FROM PUBLIC, anon, authenticated;
