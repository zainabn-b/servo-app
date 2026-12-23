-- Keep PKR as the default while allowing existing and future USD/PKR records.
-- Ensure order RPCs preserve the selected service/order currency.
BEGIN;

DO $currency_preflight$
DECLARE
  v_constraint record;
  v_function record;
BEGIN
  IF to_regclass('public.services') IS NULL
    OR to_regclass('public.orders') IS NULL
    OR to_regclass('public.order_applications') IS NULL THEN
    RAISE EXCEPTION 'Required ServO currency tables are missing';
  END IF;

  IF to_regprocedure('public.create_direct_order(uuid,numeric,text,date,text,jsonb)') IS NULL
    OR to_regprocedure('public.submit_order_application(uuid,numeric,text)') IS NULL THEN
    RAISE EXCEPTION 'Expected ServO currency RPCs are missing';
  END IF;

  IF to_regrole('authenticated') IS NULL OR to_regrole('anon') IS NULL THEN
    RAISE EXCEPTION 'Expected Supabase authenticated and anon roles are missing';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.services WHERE currency_code NOT IN ('USD', 'PKR')
  ) OR EXISTS (
    SELECT 1 FROM public.orders WHERE currency_code NOT IN ('USD', 'PKR')
  ) OR EXISTS (
    SELECT 1 FROM public.order_applications WHERE currency_code NOT IN ('USD', 'PKR')
  ) THEN
    RAISE EXCEPTION 'Unexpected currency data found; no currency constraints were changed';
  END IF;

  FOR v_constraint IN
    SELECT n.nspname AS schema_name, r.relname AS table_name, c.conname,
           pg_catalog.pg_get_constraintdef(c.oid) AS definition
    FROM pg_catalog.pg_constraint c
    JOIN pg_catalog.pg_class r ON r.oid = c.conrelid
    JOIN pg_catalog.pg_namespace n ON n.oid = r.relnamespace
    WHERE n.nspname = 'public'
      AND c.contype = 'c'
      AND c.conname IN (
        'services_currency_code_check',
        'orders_currency_code_check',
        'order_applications_currency_code_check'
      )
  LOOP
    IF (v_constraint.table_name, v_constraint.conname) NOT IN (
      ('services', 'services_currency_code_check'),
      ('orders', 'orders_currency_code_check'),
      ('order_applications', 'order_applications_currency_code_check')
    ) OR pg_catalog.regexp_replace(
      pg_catalog.lower(v_constraint.definition), '[[:space:]()]', '', 'g'
    ) <> $expected_check$checkcurrency_code='pkr'::bpchar$expected_check$ THEN
      RAISE EXCEPTION 'Unexpected currency constraint definition on public.%: %',
        v_constraint.table_name, v_constraint.definition;
    END IF;
  END LOOP;

  IF (SELECT count(*) FROM pg_catalog.pg_constraint c
      JOIN pg_catalog.pg_class r ON r.oid = c.conrelid
      JOIN pg_catalog.pg_namespace n ON n.oid = r.relnamespace
      WHERE n.nspname = 'public' AND c.contype = 'c'
        AND (r.relname, c.conname) IN (
          ('services', 'services_currency_code_check'),
          ('orders', 'orders_currency_code_check'),
          ('order_applications', 'order_applications_currency_code_check')
        ) AND c.convalidated) <> 3 THEN
    RAISE EXCEPTION 'Expected validated PKR-only currency constraints were not all found';
  END IF;

  IF (SELECT count(*) FROM information_schema.columns
      WHERE table_schema = 'public'
        AND column_name = 'currency_code'
        AND table_name IN ('services', 'orders', 'order_applications')
        AND column_default IS NOT NULL
        AND pg_catalog.upper(column_default) LIKE '%PKR%') <> 3 THEN
    RAISE EXCEPTION 'All three currency columns must retain their PKR defaults';
  END IF;

  SELECT p.prosecdef, p.proconfig, p.prosrc
  INTO v_function
  FROM pg_catalog.pg_proc p
  WHERE p.oid = to_regprocedure(
    'public.create_direct_order(uuid,numeric,text,date,text,jsonb)'
  );
  IF NOT FOUND OR NOT v_function.prosecdef
    OR NOT COALESCE(v_function.proconfig @> ARRAY['search_path=""']::text[], false)
    OR pg_catalog.strpos(v_function.prosrc, '''PKR''') = 0
    OR pg_catalog.strpos(v_function.prosrc, 'v_service.currency_code') > 0 THEN
    RAISE EXCEPTION 'create_direct_order does not match the reviewed hosted PKR-hardcoded baseline';
  END IF;
  IF NOT has_function_privilege(
       'authenticated',
       to_regprocedure('public.create_direct_order(uuid,numeric,text,date,text,jsonb)'),
       'EXECUTE'
     )
    OR has_function_privilege(
       'anon',
       to_regprocedure('public.create_direct_order(uuid,numeric,text,date,text,jsonb)'),
       'EXECUTE'
     )
    OR EXISTS (
       SELECT 1
       FROM pg_catalog.pg_proc p
       CROSS JOIN LATERAL pg_catalog.aclexplode(
         COALESCE(p.proacl, pg_catalog.acldefault('f', p.proowner))
       ) acl
       WHERE p.oid = to_regprocedure(
         'public.create_direct_order(uuid,numeric,text,date,text,jsonb)'
       )
         AND acl.grantee = 0
         AND acl.privilege_type = 'EXECUTE'
     ) THEN
    RAISE EXCEPTION 'create_direct_order EXECUTE privileges differ from the reviewed ACL';
  END IF;

  SELECT p.prosecdef, p.proconfig, p.prosrc
  INTO v_function
  FROM pg_catalog.pg_proc p
  WHERE p.oid = to_regprocedure(
    'public.submit_order_application(uuid,numeric,text)'
  );
  IF NOT FOUND OR NOT v_function.prosecdef
    OR NOT COALESCE(v_function.proconfig @> ARRAY['search_path=""']::text[], false)
    OR pg_catalog.strpos(v_function.prosrc, '''PKR''') = 0
    OR pg_catalog.strpos(v_function.prosrc, 'v_order.currency_code') > 0 THEN
    RAISE EXCEPTION 'submit_order_application does not match the reviewed hosted PKR-hardcoded baseline';
  END IF;
  IF NOT has_function_privilege(
       'authenticated',
       to_regprocedure('public.submit_order_application(uuid,numeric,text)'),
       'EXECUTE'
     )
    OR has_function_privilege(
       'anon',
       to_regprocedure('public.submit_order_application(uuid,numeric,text)'),
       'EXECUTE'
     )
    OR EXISTS (
       SELECT 1
       FROM pg_catalog.pg_proc p
       CROSS JOIN LATERAL pg_catalog.aclexplode(
         COALESCE(p.proacl, pg_catalog.acldefault('f', p.proowner))
       ) acl
       WHERE p.oid = to_regprocedure(
         'public.submit_order_application(uuid,numeric,text)'
       )
         AND acl.grantee = 0
         AND acl.privilege_type = 'EXECUTE'
     ) THEN
    RAISE EXCEPTION 'submit_order_application EXECUTE privileges differ from the reviewed ACL';
  END IF;
END;
$currency_preflight$;

ALTER TABLE public.services
  DROP CONSTRAINT services_currency_code_check,
  ADD CONSTRAINT services_currency_code_check
    CHECK (currency_code IN ('USD', 'PKR'));

ALTER TABLE public.orders
  DROP CONSTRAINT orders_currency_code_check,
  ADD CONSTRAINT orders_currency_code_check
    CHECK (currency_code IN ('USD', 'PKR'));

ALTER TABLE public.order_applications
  DROP CONSTRAINT order_applications_currency_code_check,
  ADD CONSTRAINT order_applications_currency_code_check
    CHECK (currency_code IN ('USD', 'PKR'));

-- CREATE OR REPLACE preserves each existing function owner and ACL.
-- No GRANT or ownership changes are made by this migration.
CREATE OR REPLACE FUNCTION public.create_direct_order(
  p_service_id uuid, p_price_offer numeric, p_description text,
  p_service_date date, p_service_time text, p_location jsonb
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order_id uuid;
  v_service public.services%ROWTYPE;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_service FROM public.services WHERE id = p_service_id;
  IF NOT FOUND OR v_service.is_active IS DISTINCT FROM TRUE
    OR NOT private.is_active_profile(v_service.professional_id) THEN
    RAISE EXCEPTION 'Active service not found' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.orders (
    customer_id, professional_id, service_id, category_name, service_name,
    order_type, status, price_offer, currency_code, description,
    service_date, service_time, location
  ) VALUES (
    auth.uid(), v_service.professional_id, v_service.id, v_service.category_name,
    v_service.service_name, 'customer_request', 'assigned', p_price_offer,
    v_service.currency_code, p_description, p_service_date, p_service_time,
    p_location
  ) RETURNING id INTO v_order_id;

  PERFORM private.record_order_activity(v_order_id, 'order_assigned',
    jsonb_build_object('professional_id', v_service.professional_id));
  PERFORM private.insert_notification(v_service.professional_id,
    'A customer requested your service: ' || v_service.service_name, v_order_id,
    'New service request', 'order_assigned');
  RETURN v_order_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.submit_order_application(
  p_order_id uuid, p_price_offer numeric, p_message text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_application_id uuid;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.order_type <> 'customer_post'
    OR v_order.status NOT IN ('waiting', 'pending') THEN
    RAISE EXCEPTION 'Order is not accepting applications' USING ERRCODE = '55000';
  END IF;
  IF v_order.customer_id = auth.uid() THEN
    RAISE EXCEPTION 'Customer cannot apply to own order' USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.order_applications (
    order_id, professional_id, price_offer, currency_code, message
  ) VALUES (
    p_order_id, auth.uid(), p_price_offer, v_order.currency_code, p_message
  )
  RETURNING id INTO v_application_id;
  PERFORM private.record_order_activity(p_order_id, 'professional_applied',
    jsonb_build_object('application_id', v_application_id));
  PERFORM private.insert_notification(v_order.customer_id,
    'A professional applied to your service request', p_order_id,
    'New application', 'professional_applied');
  RETURN v_application_id;
END;
$$;

COMMIT;

-- Post-deployment verification (run manually as read-only SQL if desired):
-- SELECT CASE WHEN count(*) FILTER (WHERE constraint_ok AND default_ok) = 3
--   THEN 'PASS' ELSE 'FAIL' END AS result,
--   'USD/PKR checks and PKR defaults' AS check_name
-- FROM (
--   SELECT e.table_name,
--     COALESCE(
--       pg_catalog.upper(pg_catalog.pg_get_constraintdef(c.oid)) LIKE '%USD%'
--       AND pg_catalog.upper(pg_catalog.pg_get_constraintdef(c.oid)) LIKE '%PKR%',
--       false
--     ) AS constraint_ok,
--     COALESCE(pg_catalog.upper(col.column_default) LIKE '%PKR%', false) AS default_ok
--   FROM (VALUES
--     ('services','services_currency_code_check'),
--     ('orders','orders_currency_code_check'),
--     ('order_applications','order_applications_currency_code_check')
--   ) AS e(table_name,constraint_name)
--   LEFT JOIN pg_catalog.pg_class r
--     ON r.oid = pg_catalog.to_regclass('public.' || e.table_name)
--   LEFT JOIN pg_catalog.pg_constraint c
--     ON c.conrelid = r.oid AND c.conname = e.constraint_name AND c.contype = 'c'
--   LEFT JOIN information_schema.columns col
--     ON col.table_schema = 'public' AND col.table_name = e.table_name
--    AND col.column_name = 'currency_code'
-- ) checks;
--
-- WITH expected(function_name, function_signature, required_source_token) AS (
--   VALUES
--     ('create_direct_order', 'public.create_direct_order(uuid,numeric,text,date,text,jsonb)',
--      'v_service.currency_code'),
--     ('submit_order_application', 'public.submit_order_application(uuid,numeric,text)',
--      'v_order.currency_code')
-- ), rpc AS (
--   SELECT e.*, p.oid, p.prosecdef, p.proconfig, p.prosrc, p.proowner, p.proacl
--   FROM expected e
--   LEFT JOIN pg_catalog.pg_proc p
--     ON p.oid = pg_catalog.to_regprocedure(e.function_signature)
-- )
-- SELECT
--   CASE WHEN oid IS NOT NULL AND prosecdef
--          AND proconfig @> ARRAY['search_path=""']::text[]
--          AND pg_catalog.strpos(prosrc, required_source_token) > 0
--          AND (function_name <> 'create_direct_order' OR
--               pg_catalog.strpos(prosrc, 'v_service.is_active IS DISTINCT FROM TRUE') > 0)
--          AND has_function_privilege('authenticated', oid, 'EXECUTE')
--          AND NOT has_function_privilege('anon', oid, 'EXECUTE')
--          AND NOT EXISTS (
--            SELECT 1 FROM pg_catalog.aclexplode(
--              COALESCE(proacl, pg_catalog.acldefault('f', proowner))
--            ) acl WHERE acl.grantee = 0 AND acl.privilege_type = 'EXECUTE'
--          )
--        THEN 'PASS' ELSE 'FAIL' END AS result,
--   function_name || ' security, currency, activity policy, and execute ACL' AS check_name
-- FROM rpc;
