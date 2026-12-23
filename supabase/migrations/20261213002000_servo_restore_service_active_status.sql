BEGIN;

DO $preflight$
DECLARE
  v_direct_order_oid oid;
BEGIN
  IF to_regclass('public.services') IS NULL
    OR to_regclass('public.orders') IS NULL THEN
    RAISE EXCEPTION 'Required ServO services or orders table is missing';
  END IF;

  IF to_regprocedure('private.is_active()') IS NULL
    OR to_regprocedure('private.has_role(text)') IS NULL
    OR to_regprocedure('private.is_active_profile(uuid)') IS NULL
    OR to_regprocedure('private.record_order_activity(uuid,text,jsonb)') IS NULL
    OR to_regprocedure('private.insert_notification(uuid,text,uuid,text,text)') IS NULL THEN
    RAISE EXCEPTION 'Required ServO service-order helper functions are missing';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_class AS c
    JOIN pg_catalog.pg_namespace AS n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = 'services'
      AND c.relrowsecurity
  ) THEN
    RAISE EXCEPTION 'Row-level security must be enabled on public.services';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_catalog.pg_attribute AS a
    LEFT JOIN pg_catalog.pg_attrdef AS d
      ON d.adrelid = a.attrelid
      AND d.adnum = a.attnum
    WHERE a.attrelid = 'public.services'::regclass
      AND a.attname = 'is_active'
      AND a.attnum > 0
      AND NOT a.attisdropped
      AND (
        a.atttypid <> 'boolean'::regtype
        OR NOT a.attnotnull
        OR d.adbin IS NULL
        OR pg_catalog.pg_get_expr(d.adbin, d.adrelid) IS DISTINCT FROM 'true'
      )
  ) THEN
    RAISE EXCEPTION
      'Existing services.is_active has an unexpected definition; inspect it before applying';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'services'
      AND policyname = 'services_update_own'
      AND permissive = 'PERMISSIVE'
      AND cmd = 'UPDATE'
      AND roles @> ARRAY['authenticated']::name[]
      AND qual IS NOT NULL
      AND with_check IS NOT NULL
      AND position('private.is_active()' IN lower(qual)) > 0
      AND position('private.has_role' IN lower(qual)) > 0
      AND position('professional_id' IN lower(qual)) > 0
      AND position('auth.uid()' IN lower(qual)) > 0
      AND position(' OR ' IN upper(qual)) = 0
      AND position('private.is_active()' IN lower(with_check)) > 0
      AND position('private.has_role' IN lower(with_check)) > 0
      AND position('professional_id' IN lower(with_check)) > 0
      AND position('auth.uid()' IN lower(with_check)) > 0
      AND position(' OR ' IN upper(with_check)) = 0
  ) THEN
    RAISE EXCEPTION
      'Expected owner-scoped services_update_own policy is missing or differs; inspect hosted policies';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'services'
      AND policyname = 'services_admin_update'
      AND (
        permissive <> 'PERMISSIVE'
        OR cmd <> 'UPDATE'
        OR NOT (roles @> ARRAY['authenticated']::name[])
        OR qual IS NULL
        OR with_check IS NULL
        OR position('private.is_active()' IN lower(qual)) = 0
        OR position('private.is_admin()' IN lower(qual)) = 0
        OR position(' OR ' IN upper(qual)) > 0
        OR position('private.is_active()' IN lower(with_check)) = 0
        OR position('private.is_admin()' IN lower(with_check)) = 0
        OR position(' OR ' IN upper(with_check)) > 0
      )
  ) THEN
    RAISE EXCEPTION
      'Existing services_admin_update policy is broader or differs; inspect before applying';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'services'
      AND cmd IN ('UPDATE', 'ALL')
      AND permissive = 'PERMISSIVE'
      AND (
        roles @> ARRAY['authenticated']::name[]
        OR roles @> ARRAY['public']::name[]
      )
      AND policyname NOT IN ('services_update_own', 'services_admin_update')
  ) THEN
    RAISE EXCEPTION
      'Unexpected permissive services UPDATE policy found; inspect before granting status updates';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'services'
      AND cmd IN ('UPDATE', 'ALL')
      AND permissive = 'RESTRICTIVE'
      AND (
        roles @> ARRAY['authenticated']::name[]
        OR roles @> ARRAY['public']::name[]
      )
  ) THEN
    RAISE EXCEPTION
      'Existing restrictive services UPDATE policy found; inspect before applying';
  END IF;

  v_direct_order_oid :=
    to_regprocedure('public.create_direct_order(uuid,numeric,text,date,text,jsonb)');
  IF v_direct_order_oid IS NULL OR NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_proc AS p
    WHERE p.oid = v_direct_order_oid
      AND p.prosecdef
      AND p.proconfig @> ARRAY['search_path=""']::text[]
      AND has_function_privilege('authenticated', p.oid, 'EXECUTE')
      AND p.prosrc ILIKE '%private.is_active()%'
      AND p.prosrc ILIKE '%private.has_role%'
      AND p.prosrc ILIKE '%private.is_active_profile%'
      AND p.prosrc ILIKE '%private.record_order_activity%'
      AND p.prosrc ILIKE '%private.insert_notification%'
  ) THEN
    RAISE EXCEPTION
      'create_direct_order is missing or differs from the expected secured RPC; inspect its deployed definition';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_proc AS p
    WHERE p.oid = to_regprocedure('public.admin_set_service_active(uuid,boolean)')
      AND p.prosecdef
      AND p.proconfig @> ARRAY['search_path=""']::text[]
      AND has_function_privilege('authenticated', p.oid, 'EXECUTE')
      AND p.prosrc ILIKE '%private.is_admin()%'
      AND p.prosrc ILIKE '%is_active = p_is_active%'
      AND p.prosrc ILIKE '%private.write_admin_audit%'
  ) THEN
    RAISE EXCEPTION
      'admin_set_service_active is missing or differs from the expected secured RPC';
  END IF;
END;
$preflight$;

ALTER TABLE public.services
  ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;

GRANT UPDATE (is_active) ON public.services TO authenticated;

DO $function_patch$
DECLARE
  v_function_oid oid :=
    to_regprocedure('public.create_direct_order(uuid,numeric,text,date,text,jsonb)');
  v_function_definition text;
  v_pattern text :=
    'IF[[:space:]]+NOT[[:space:]]+FOUND[[:space:]]+OR[[:space:]]+NOT[[:space:]]+private[.]is_active_profile[[:space:]]*[(][[:space:]]*v_service[.]professional_id[[:space:]]*[)][[:space:]]+THEN';
  v_replacement text :=
    'IF NOT FOUND OR v_service.is_active IS DISTINCT FROM TRUE OR NOT private.is_active_profile(v_service.professional_id) THEN';
  v_match_count integer;
BEGIN
  v_function_definition := pg_catalog.pg_get_functiondef(v_function_oid);

  SELECT count(*)
  INTO v_match_count
  FROM regexp_matches(v_function_definition, v_pattern, 'gi');

  IF v_match_count <> 1 THEN
    RAISE EXCEPTION
      'Expected exactly one active-professional service guard in create_direct_order; inspect its deployed definition';
  END IF;

  EXECUTE regexp_replace(
    v_function_definition,
    v_pattern,
    v_replacement,
    'i'
  );
END;
$function_patch$;

COMMIT;
