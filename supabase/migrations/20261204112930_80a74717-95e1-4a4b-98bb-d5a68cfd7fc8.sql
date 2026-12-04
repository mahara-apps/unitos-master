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