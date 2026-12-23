BEGIN;

DO $preflight$
BEGIN
  IF to_regclass('public.services') IS NULL THEN
    RAISE EXCEPTION 'Required ServO services table is missing';
  END IF;

  IF to_regprocedure('private.is_active()') IS NULL
    OR to_regprocedure('private.is_active_profile(uuid)') IS NULL
    OR to_regprocedure('private.is_admin()') IS NULL
    OR to_regprocedure('private.has_role(text)') IS NULL THEN
    RAISE EXCEPTION 'Required ServO authorization functions are missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_class AS c
    JOIN pg_catalog.pg_namespace AS n
      ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = 'services'
      AND c.relrowsecurity
  ) THEN
    RAISE EXCEPTION 'Row-level security must be enabled on public.services';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'services'
      AND policyname = 'services_select_active'
      AND permissive = 'PERMISSIVE'
      AND cmd = 'SELECT'
      AND roles @> ARRAY['authenticated']::name[]
  ) THEN
    RAISE EXCEPTION 'Expected services_select_active policy is missing; inspect hosted policies';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'services'
      AND policyname IN ('services_select_own', 'services_select_role_scope')
  ) THEN
    RAISE EXCEPTION 'A target service SELECT policy already exists; inspect before applying';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'services'
      AND cmd IN ('SELECT', 'ALL')
      AND permissive = 'RESTRICTIVE'
      AND (
        roles @> ARRAY['authenticated']::name[]
        OR roles @> ARRAY['public']::name[]
      )
  ) THEN
    RAISE EXCEPTION 'Existing restrictive service SELECT policy found; inspect before applying';
  END IF;
END;
$preflight$;

CREATE POLICY services_select_own ON public.services
FOR SELECT TO authenticated
USING (
  private.is_active()
  AND private.has_role('professional')
  AND professional_id = auth.uid()
);

CREATE POLICY services_select_role_scope ON public.services
AS RESTRICTIVE
FOR SELECT TO authenticated
USING (
  private.is_active()
  AND (
    private.is_admin()
    OR (
      private.has_role('professional')
      AND professional_id = auth.uid()
    )
    OR (
      private.has_role('customer')
      AND is_active
      AND private.is_active_profile(professional_id)
    )
  )
);

COMMIT;
