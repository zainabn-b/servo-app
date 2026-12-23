BEGIN;

DO $preflight$
BEGIN
  IF to_regclass('public.profile_addresses') IS NOT NULL
    OR to_regclass('public.saved_services') IS NOT NULL
    OR to_regclass('public.platform_settings') IS NOT NULL THEN
    RAISE EXCEPTION
      'A target table already exists; inspect it before applying this migration';
  END IF;

  IF to_regclass('public.profiles') IS NULL
    OR to_regclass('public.services') IS NULL THEN
    RAISE EXCEPTION
      'Required ServO profiles or services table is missing';
  END IF;

  IF to_regprocedure('private.set_updated_at()') IS NULL
    OR to_regprocedure('private.is_active()') IS NULL
    OR to_regprocedure('private.is_admin()') IS NULL
    OR to_regprocedure('private.has_role(text)') IS NULL THEN
    RAISE EXCEPTION
      'Required ServO helper functions are missing';
  END IF;
END;
$preflight$;

CREATE TABLE public.profile_addresses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  profile_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  label text NOT NULL DEFAULT 'Home',
  address_line text NOT NULL,
  city text NOT NULL,
  region text,
  postal_code text,
  country text NOT NULL,
  latitude double precision,
  longitude double precision,
  is_default boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX profile_addresses_one_default
  ON public.profile_addresses(profile_id) WHERE is_default;
CREATE INDEX profile_addresses_profile_created_idx
  ON public.profile_addresses(profile_id, created_at DESC);

CREATE TABLE public.saved_services (
  profile_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  service_id uuid NOT NULL REFERENCES public.services(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (profile_id, service_id)
);

CREATE TABLE public.platform_settings (
  setting_key text PRIMARY KEY,
  setting_value jsonb NOT NULL DEFAULT '{}'::jsonb,
  description text,
  updated_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.platform_settings(setting_key, setting_value, description) VALUES
  ('platform_name', to_jsonb('ServO'::text), 'Application display name'),
  ('default_currency', to_jsonb('PKR'::text), 'Currency used for displayed service prices'),
  ('support_email', to_jsonb('support@servo.example'::text), 'Customer support email');

CREATE TRIGGER profile_addresses_set_updated_at
BEFORE UPDATE ON public.profile_addresses
FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();

DO $platform_settings_trigger$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_catalog.pg_trigger
    WHERE tgrelid = 'public.platform_settings'::regclass
      AND tgname = 'platform_settings_set_updated_at'
      AND NOT tgisinternal
  ) THEN
    EXECUTE 'CREATE TRIGGER platform_settings_set_updated_at
      BEFORE UPDATE ON public.platform_settings
      FOR EACH ROW EXECUTE FUNCTION private.set_updated_at()';
  END IF;
END;
$platform_settings_trigger$;

ALTER TABLE public.profile_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.saved_services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.platform_settings ENABLE ROW LEVEL SECURITY;

CREATE POLICY profile_addresses_manage_own ON public.profile_addresses
FOR ALL TO authenticated
USING (
  private.is_active() AND profile_id = auth.uid()
  AND private.has_role('customer')
)
WITH CHECK (
  private.is_active() AND profile_id = auth.uid()
  AND private.has_role('customer')
);

CREATE POLICY saved_services_manage_own ON public.saved_services
FOR ALL TO authenticated
USING (
  private.is_active() AND profile_id = auth.uid()
  AND private.has_role('customer')
)
WITH CHECK (
  private.is_active() AND profile_id = auth.uid()
  AND private.has_role('customer')
);

CREATE POLICY platform_settings_admin_only ON public.platform_settings
FOR ALL TO authenticated
USING (private.is_active() AND private.is_admin())
WITH CHECK (private.is_active() AND private.is_admin());

REVOKE ALL ON TABLE
  public.profile_addresses,
  public.saved_services,
  public.platform_settings
FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE
  public.profile_addresses,
  public.saved_services,
  public.platform_settings
TO authenticated;

GRANT INSERT (
  profile_id, label, address_line, city, region, postal_code,
  country, latitude, longitude, is_default
) ON public.profile_addresses TO authenticated;
GRANT UPDATE (
  label, address_line, city, region, postal_code,
  country, latitude, longitude, is_default
) ON public.profile_addresses TO authenticated;
GRANT DELETE ON public.profile_addresses TO authenticated;

GRANT INSERT (profile_id, service_id)
  ON public.saved_services TO authenticated;
GRANT DELETE ON public.saved_services TO authenticated;

GRANT INSERT, UPDATE ON public.platform_settings TO authenticated;

COMMIT;
