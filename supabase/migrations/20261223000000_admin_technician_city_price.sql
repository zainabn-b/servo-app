BEGIN;

ALTER TABLE public.professionals
  ADD COLUMN IF NOT EXISTS base_price numeric(12,2);

DO $price_constraint$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid = 'public.professionals'::regclass
      AND conname = 'professionals_base_price_nonnegative_check'
  ) THEN
    ALTER TABLE public.professionals
      ADD CONSTRAINT professionals_base_price_nonnegative_check
      CHECK (base_price IS NULL OR base_price >= 0);
  END IF;
END;
$price_constraint$;

CREATE OR REPLACE FUNCTION public.admin_list_profiles_v2()
RETURNS TABLE (
  profile_id uuid, role text, name text, email text,
  profile_image_url text, created_at timestamptz, is_disabled boolean,
  city text, base_price numeric
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;
  RETURN QUERY
  SELECT p.id, p.role, p.name, u.email::text, p.profile_image_url,
    p.created_at, ac.is_disabled, p.city, pr.base_price
  FROM public.profiles AS p
  JOIN auth.users AS u ON u.id = p.id
  JOIN public.account_controls AS ac ON ac.profile_id = p.id
  LEFT JOIN public.professionals AS pr ON pr.profile_id = p.id
  ORDER BY p.created_at DESC;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_profiles_v2() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_profiles_v2() TO authenticated;

COMMIT;
