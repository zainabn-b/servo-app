BEGIN;

DO $preflight$
BEGIN
  IF to_regclass('public.profiles') IS NULL
    OR to_regclass('public.services') IS NULL
    OR to_regclass('public.professionals') IS NULL
    OR to_regclass('public.account_controls') IS NULL
    OR to_regprocedure('private.handle_new_auth_user()') IS NULL THEN
    RAISE EXCEPTION 'ServO base Auth/profile/service schema is missing; inspect before applying city support';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_trigger AS t
    JOIN pg_catalog.pg_class AS c ON c.oid=t.tgrelid
    JOIN pg_catalog.pg_namespace AS n ON n.oid=c.relnamespace
    WHERE n.nspname='auth' AND c.relname='users'
      AND t.tgname='on_auth_user_created_servo' AND NOT t.tgisinternal
      AND t.tgenabled IN ('O','A')
      AND t.tgtype=5
      AND t.tgfoid=to_regprocedure('private.handle_new_auth_user()')
  ) THEN
    RAISE EXCEPTION 'Expected enabled ServO Auth provisioning trigger was not found';
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_proc AS p
    JOIN pg_catalog.pg_namespace AS n ON n.oid=p.pronamespace
    WHERE n.nspname='private'
      AND p.proname='handle_new_auth_user'
      AND p.oid=to_regprocedure('private.handle_new_auth_user()')
      AND p.prosecdef
      AND p.proconfig @> ARRAY['search_path=""']::text[]
      AND md5(replace(p.prosrc, chr(13)||chr(10), chr(10))) = 'f791e0bb5ecd1bc0d25543a4a7e8923b'
  ) THEN
    RAISE EXCEPTION 'Auth provisioning function differs from the reviewed local base definition; inspect before replacing it';
  END IF;
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='profiles'
      AND column_name='city' AND data_type <> 'text'
  ) OR EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='services'
      AND column_name='description' AND data_type <> 'text'
  ) THEN
    RAISE EXCEPTION 'Existing city or service description column has an unexpected type';
  END IF;
END;
$preflight$;

ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS city text;
ALTER TABLE public.services ADD COLUMN IF NOT EXISTS description text;

DO $city_constraint$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid='public.profiles'::regclass
      AND conname='profiles_city_nonempty_check'
      AND pg_catalog.pg_get_constraintdef(oid) NOT ILIKE '%length(btrim(city))%'
  ) THEN
    RAISE EXCEPTION 'Existing profiles_city_nonempty_check has an unexpected definition';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid='public.profiles'::regclass
      AND conname='profiles_city_nonempty_check'
  ) THEN
    ALTER TABLE public.profiles
      ADD CONSTRAINT profiles_city_nonempty_check
      CHECK (city IS NULL OR length(btrim(city)) BETWEEN 1 AND 100);
  END IF;
END;
$city_constraint$;

GRANT SELECT (city) ON public.profiles TO authenticated;
REVOKE UPDATE (city) ON public.profiles FROM authenticated;

CREATE OR REPLACE FUNCTION private.handle_new_auth_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_role text;
BEGIN
  v_role := lower(COALESCE(NEW.raw_user_meta_data ->> 'role', 'customer'));
  IF v_role NOT IN ('customer', 'professional') THEN
    RAISE EXCEPTION 'Public signup role must be customer or professional'
      USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.profiles (id, role, name, whatsapp, city)
  VALUES (
    NEW.id,
    v_role,
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'name'), ''),
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'whatsapp'), ''),
    CASE WHEN v_role = 'professional'
      THEN NULLIF(btrim(NEW.raw_user_meta_data ->> 'city'), '')
      ELSE NULL
    END
  );
  INSERT INTO public.account_controls (profile_id) VALUES (NEW.id);
  IF v_role = 'customer' THEN
    INSERT INTO public.customers (profile_id) VALUES (NEW.id);
  ELSE
    INSERT INTO public.professionals (profile_id) VALUES (NEW.id);
  END IF;
  RETURN NEW;
END;
$$;

COMMIT;
