-- Secure technician onboarding, location, availability and approval gate.
-- Review against the hosted schema before applying; this is not auto-applied.
BEGIN;

ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS area text;
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS is_test_account boolean NOT NULL DEFAULT false;
ALTER TABLE public.customers ADD COLUMN IF NOT EXISTS date_of_birth date;
ALTER TABLE public.professionals
  ADD COLUMN IF NOT EXISTS base_price numeric(12,2),
  ADD COLUMN IF NOT EXISTS approval_status text NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS approval_reviewed_at timestamptz,
  ADD COLUMN IF NOT EXISTS approval_reviewed_by uuid REFERENCES public.profiles(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS approval_rejection_reason text,
  ADD COLUMN IF NOT EXISTS experience_years smallint,
  ADD COLUMN IF NOT EXISTS skills text[] NOT NULL DEFAULT ARRAY[]::text[],
  ADD COLUMN IF NOT EXISTS availability_status text NOT NULL DEFAULT 'available';
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS service_hours smallint NOT NULL DEFAULT 1;

-- Catalog taxonomy only; these are service types, not technician or booking records.
INSERT INTO public.service_categories (name, parent_id, sort_order) VALUES
  ('AC Repair', NULL, 10),
  ('Refrigerator Repair', NULL, 11),
  ('Electrician', NULL, 12),
  ('Plumber', NULL, 13),
  ('Carpenter', NULL, 14),
  ('Painter', NULL, 15),
  ('Kitchen Repair', NULL, 16),
  ('Washing Machine Repair', NULL, 17),
  ('Appliance Repair', NULL, 18),
  ('AC Technician', NULL, 20),
  ('Electrician', NULL, 21),
  ('Plumber', NULL, 22),
  ('Carpenter', NULL, 23),
  ('Painter', NULL, 24),
  ('General Home Maintenance', NULL, 19)
ON CONFLICT (name) DO NOTHING;

DO $constraints$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid='public.professionals'::regclass
      AND conname='professionals_approval_status_check') THEN
    ALTER TABLE public.professionals ADD CONSTRAINT professionals_approval_status_check
      CHECK (approval_status IN ('pending','approved','rejected'));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid='public.professionals'::regclass
      AND conname='professionals_base_price_nonnegative_check') THEN
    ALTER TABLE public.professionals ADD CONSTRAINT professionals_base_price_nonnegative_check
      CHECK (base_price IS NULL OR base_price >= 0);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid='public.orders'::regclass AND conname='orders_service_hours_range_check') THEN
    ALTER TABLE public.orders ADD CONSTRAINT orders_service_hours_range_check
      CHECK (service_hours BETWEEN 1 AND 24);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid='public.professionals'::regclass
      AND conname='professionals_approval_review_check') THEN
    ALTER TABLE public.professionals ADD CONSTRAINT professionals_approval_review_check
      CHECK ((approval_status='pending' AND approval_reviewed_at IS NULL AND approval_reviewed_by IS NULL)
        OR (approval_status IN ('approved','rejected') AND approval_reviewed_at IS NOT NULL AND approval_reviewed_by IS NOT NULL));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid='public.professionals'::regclass
      AND conname='professionals_availability_status_check') THEN
    ALTER TABLE public.professionals ADD CONSTRAINT professionals_availability_status_check
      CHECK (availability_status IN ('available','unavailable'));
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid='public.professionals'::regclass
      AND conname='professionals_experience_years_check') THEN
    ALTER TABLE public.professionals ADD CONSTRAINT professionals_experience_years_check
      CHECK (experience_years IS NULL OR experience_years BETWEEN 0 AND 60);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid='public.profiles'::regclass
      AND conname='profiles_area_nonempty_check') THEN
    ALTER TABLE public.profiles ADD CONSTRAINT profiles_area_nonempty_check
      CHECK (area IS NULL OR length(btrim(area)) BETWEEN 1 AND 120);
  END IF;
END;
$constraints$;

CREATE INDEX IF NOT EXISTS professionals_approval_availability_idx
  ON public.professionals (approval_status, availability_status);

CREATE OR REPLACE FUNCTION private.is_approved_professional(p_profile_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.professionals AS pr
    JOIN public.profiles AS p ON p.id=pr.profile_id
    JOIN public.account_controls AS ac ON ac.profile_id=p.id
    WHERE pr.profile_id=p_profile_id AND p.role='professional'
      AND NOT ac.is_disabled AND pr.approval_status='approved'
      AND pr.availability_status='available'
  )
$$;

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

  INSERT INTO public.profiles (id, role, name, whatsapp, city, area)
  VALUES (NEW.id, v_role,
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'name'), ''),
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'whatsapp'), ''),
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'city'), ''),
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'area'), ''));
  INSERT INTO public.account_controls (profile_id) VALUES (NEW.id);
  IF v_role = 'customer' THEN
    INSERT INTO public.customers (profile_id, date_of_birth)
    VALUES (NEW.id, CASE
      WHEN COALESCE(NEW.raw_user_meta_data ->> 'date_of_birth','') ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
        THEN (NEW.raw_user_meta_data ->> 'date_of_birth')::date
      ELSE NULL END);
  ELSE
    INSERT INTO public.professionals (profile_id, experience_years, skills)
    VALUES (
      NEW.id,
      CASE WHEN COALESCE(NEW.raw_user_meta_data ->> 'experience_years','') ~ '^[0-9]{1,2}$'
        THEN (NEW.raw_user_meta_data ->> 'experience_years')::integer END,
      COALESCE(ARRAY(SELECT jsonb_array_elements_text(
        CASE WHEN jsonb_typeof(NEW.raw_user_meta_data -> 'skills')='array'
          THEN NEW.raw_user_meta_data -> 'skills' ELSE '[]'::jsonb END
      )), ARRAY[]::text[])
    );
  END IF;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_review_professional_application(
  p_profile_id uuid, p_decision text, p_rejection_reason text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_before jsonb;
  v_email_confirmed_at timestamptz;
  v_reason text := NULLIF(btrim(p_rejection_reason), '');
BEGIN
  IF NOT private.is_active() OR NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE='42501';
  END IF;
  IF p_decision IS NULL OR p_decision NOT IN ('approved','rejected') THEN
    RAISE EXCEPTION 'Decision must be approved or rejected' USING ERRCODE='22023';
  END IF;
  IF p_decision='rejected' AND (v_reason IS NULL OR length(v_reason) > 1000) THEN
    RAISE EXCEPTION 'A rejection reason of at most 1000 characters is required' USING ERRCODE='22023';
  END IF;
  SELECT u.email_confirmed_at INTO v_email_confirmed_at
  FROM auth.users AS u WHERE u.id=p_profile_id;
  IF NOT FOUND OR v_email_confirmed_at IS NULL THEN
    RAISE EXCEPTION 'Technician must verify their invited email before review' USING ERRCODE='42501';
  END IF;
  SELECT jsonb_build_object('approval_status',pr.approval_status)
    INTO v_before FROM public.professionals AS pr
    JOIN public.profiles AS p ON p.id=pr.profile_id
    WHERE pr.profile_id=p_profile_id AND p.role='professional' FOR UPDATE OF pr;
  IF NOT FOUND THEN RAISE EXCEPTION 'Technician profile not found' USING ERRCODE='P0002'; END IF;

  UPDATE public.professionals SET approval_status=p_decision,
    approval_reviewed_at=statement_timestamp(), approval_reviewed_by=auth.uid(),
    approval_rejection_reason=CASE WHEN p_decision='rejected' THEN v_reason END
  WHERE profile_id=p_profile_id;
  INSERT INTO public.notifications(recipient_id,title,message,type)
  VALUES (p_profile_id,
    CASE WHEN p_decision='approved' THEN 'Technician profile approved' ELSE 'Technician profile needs changes' END,
    CASE WHEN p_decision='approved' THEN 'Your profile is approved. Publish an active service to appear to customers.'
      ELSE 'Your profile was not approved: ' || v_reason END,
    'professional_approval');
  PERFORM private.write_admin_audit('other_admin_action','professionals',p_profile_id,
    v_before,jsonb_build_object('approval_status',p_decision),
    jsonb_build_object('action','professional_application_review','reason',v_reason));
END;
$$;

CREATE OR REPLACE FUNCTION public.professional_resubmit_application()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE v_status text;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE='42501';
  END IF;
  SELECT approval_status INTO v_status FROM public.professionals
    WHERE profile_id=auth.uid() FOR UPDATE;
  IF v_status <> 'rejected' THEN
    RAISE EXCEPTION 'Only a rejected application can be resubmitted' USING ERRCODE='22023';
  END IF;
  UPDATE public.professionals SET approval_status='pending',
    approval_reviewed_at=NULL, approval_reviewed_by=NULL, approval_rejection_reason=NULL
  WHERE profile_id=auth.uid();
END;
$$;

CREATE OR REPLACE FUNCTION public.professional_set_availability(p_available boolean)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE='42501';
  END IF;
  UPDATE public.professionals SET availability_status=
    CASE WHEN p_available THEN 'available' ELSE 'unavailable' END
  WHERE profile_id=auth.uid();
END;
$$;

CREATE OR REPLACE FUNCTION private.notify_admins_professional_registration()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE v_name text;
BEGIN
  SELECT name INTO v_name FROM public.profiles WHERE id=NEW.profile_id;
  INSERT INTO public.notifications(recipient_id,title,message,type)
  SELECT p.id,'Technician registration needs review',
    COALESCE(v_name,'A technician') || ' registered or was invited. Review after email verification.',
    'professional_registration'
  FROM public.profiles AS p WHERE p.role='admin';
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS professionals_notify_admin_registration ON public.professionals;
CREATE TRIGGER professionals_notify_admin_registration
AFTER INSERT ON public.professionals
FOR EACH ROW EXECUTE FUNCTION private.notify_admins_professional_registration();

CREATE OR REPLACE FUNCTION private.guard_professional_booking_approval()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.professional_id IS NOT NULL AND NEW.status IN ('pending','assigned')
     AND NEW.order_type='customer_request'
     AND NOT private.is_approved_professional(NEW.professional_id) THEN
    RAISE EXCEPTION 'This technician is not approved and available for bookings' USING ERRCODE='42501';
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS orders_guard_professional_approval ON public.orders;
CREATE TRIGGER orders_guard_professional_approval
BEFORE INSERT ON public.orders
FOR EACH ROW EXECUTE FUNCTION private.guard_professional_booking_approval();

CREATE OR REPLACE FUNCTION private.notify_admins_order_created()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $$
BEGIN
  INSERT INTO public.notifications(recipient_id,title,message,type,order_id)
  SELECT p.id,'New customer booking',
    'A customer submitted ' || NEW.service_name || ' (' || NEW.status || ').',
    'order_created',NEW.id
  FROM public.profiles AS p WHERE p.role='admin';
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS orders_notify_admin_created ON public.orders;
CREATE TRIGGER orders_notify_admin_created
AFTER INSERT ON public.orders
FOR EACH ROW EXECUTE FUNCTION private.notify_admins_order_created();

CREATE OR REPLACE FUNCTION public.create_direct_order_with_hours(
  p_service_id uuid, p_hours smallint, p_description text,
  p_service_date date, p_service_time text, p_location jsonb
)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $$
DECLARE
  v_service public.services%ROWTYPE;
  v_order_id uuid;
BEGIN
  IF p_hours IS NULL OR p_hours NOT BETWEEN 1 AND 24 THEN
    RAISE EXCEPTION 'Service hours must be between 1 and 24' USING ERRCODE='22023';
  END IF;
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE='42501';
  END IF;
  SELECT * INTO v_service FROM public.services WHERE id=p_service_id;
  IF NOT FOUND OR v_service.is_active IS DISTINCT FROM TRUE OR
     (v_service.price IS NOT NULL AND v_service.price < 0) OR
     NOT private.is_approved_professional(v_service.professional_id) THEN
    RAISE EXCEPTION 'Approved active technician service not found' USING ERRCODE='P0002';
  END IF;
  v_order_id := public.create_direct_order(
    p_service_id, CASE WHEN v_service.price IS NULL THEN NULL ELSE v_service.price * p_hours END, p_description,
    p_service_date, p_service_time, p_location
  );
  UPDATE public.orders SET service_hours=p_hours WHERE id=v_order_id;
  RETURN v_order_id;
END;
$$;

CREATE OR REPLACE FUNCTION private.guard_professional_application_approval()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_approved_professional(NEW.professional_id) THEN
    RAISE EXCEPTION 'Technician must be approved and available before applying' USING ERRCODE='42501';
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS order_applications_guard_professional_approval ON public.order_applications;
CREATE TRIGGER order_applications_guard_professional_approval
BEFORE INSERT ON public.order_applications
FOR EACH ROW EXECUTE FUNCTION private.guard_professional_application_approval();

DROP POLICY IF EXISTS profiles_select_active_public_or_self ON public.profiles;
CREATE POLICY profiles_select_active_public_or_self ON public.profiles
FOR SELECT TO authenticated
USING (private.is_active() AND (
  id=auth.uid() OR (role='customer' AND private.is_active_profile(id))
  OR (role='professional' AND private.is_approved_professional(id))
));

DROP POLICY IF EXISTS services_select_active ON public.services;
-- Remove the older permissive policy too; Postgres combines SELECT policies with OR.
DROP POLICY IF EXISTS services_select_role_scope ON public.services;
CREATE POLICY services_select_active ON public.services
FOR SELECT TO authenticated
USING (private.is_active() AND (
  private.is_admin() OR (professional_id=auth.uid() AND private.has_role('professional'))
  OR (is_active AND private.is_approved_professional(professional_id))
));

DROP POLICY IF EXISTS professionals_select_active ON public.professionals;
CREATE POLICY professionals_select_active ON public.professionals
FOR SELECT TO authenticated
USING (private.is_active() AND (
  private.is_admin()
  OR (profile_id=auth.uid() AND private.has_role('professional'))
  OR private.is_approved_professional(profile_id)
));

CREATE OR REPLACE VIEW public.public_profiles WITH (security_invoker=true) AS
SELECT p.id,p.role,p.name,p.whatsapp,p.profile_image_url,p.profile_images,
  p.created_at,pr.badge_status,p.city,p.area,pr.approval_status,
  pr.availability_status,pr.experience_years,pr.skills
FROM public.profiles AS p
LEFT JOIN public.professionals AS pr ON pr.profile_id=p.id
WHERE p.role IN ('customer','professional');

DROP FUNCTION IF EXISTS public.admin_list_profiles_v2();
CREATE FUNCTION public.admin_list_profiles_v2()
RETURNS TABLE (
  profile_id uuid, role text, name text, email text,
  profile_image_url text, created_at timestamptz, is_disabled boolean,
  customer_number bigint, professional_number bigint, is_test_account boolean,
  city text, area text, base_price numeric, approval_status text,
  availability_status text, experience_years smallint, skills text[],
  email_confirmed boolean
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=''
AS $$
BEGIN
  IF NOT private.is_active() OR NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE='42501';
  END IF;
  RETURN QUERY
  SELECT p.id,p.role,p.name,u.email::text,p.profile_image_url,p.created_at,
    ac.is_disabled,c.customer_number,pr.professional_number,p.is_test_account,
    p.city,p.area,pr.base_price,pr.approval_status,
    pr.availability_status,pr.experience_years,pr.skills,(u.email_confirmed_at IS NOT NULL)
  FROM public.profiles AS p
  JOIN auth.users AS u ON u.id=p.id
  JOIN public.account_controls AS ac ON ac.profile_id=p.id
  LEFT JOIN public.customers AS c ON c.profile_id=p.id
  LEFT JOIN public.professionals AS pr ON pr.profile_id=p.id
  ORDER BY p.created_at DESC;
END;
$$;

GRANT SELECT (id,role,name,whatsapp,profile_image_url,profile_images,city,area,created_at)
  ON public.profiles TO authenticated;
GRANT UPDATE (name,whatsapp,profile_image_url,city,area) ON public.profiles TO authenticated;
GRANT SELECT (profile_id,badge_status,professional_number,base_price,approval_status,
  approval_reviewed_at,approval_rejection_reason,experience_years,skills,availability_status)
  ON public.professionals TO authenticated;
REVOKE ALL ON FUNCTION private.is_approved_professional(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION private.is_approved_professional(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_review_professional_application(uuid,text,text),
  public.professional_resubmit_application(), public.professional_set_availability(boolean),
  public.admin_list_profiles_v2() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.admin_review_professional_application(uuid,text,text),
  public.professional_resubmit_application(), public.professional_set_availability(boolean)
  TO authenticated;
REVOKE ALL ON FUNCTION public.create_direct_order_with_hours(uuid,smallint,text,date,text,jsonb)
  FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.create_direct_order_with_hours(uuid,smallint,text,date,text,jsonb)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_profiles_v2() TO authenticated;

-- Keep the supplied classroom accounts in the requested 1006–1025 range.
-- Existing account numbers are preserved; this only advances the new-account sequence.
DO $account_sequence$
DECLARE v_highest bigint;
BEGIN
  SELECT max(professional_number) INTO v_highest FROM public.professionals;
  IF COALESCE(v_highest,1000) <= 1005 THEN
    PERFORM setval('public.professional_account_number_seq',1005,true);
  END IF;
END;
$account_sequence$;

COMMIT;
