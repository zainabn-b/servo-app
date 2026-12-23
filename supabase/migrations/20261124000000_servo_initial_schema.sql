-- ServO initial PostgreSQL schema and security boundary.
-- CNIC encryption/decryption is intentionally NOT implemented in SQL.

BEGIN;

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon;
GRANT USAGE ON SCHEMA private TO authenticated;

CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('customer', 'professional', 'admin')),
  name text,
  whatsapp text,
  profile_image_url text,
  profile_images text[] NOT NULL DEFAULT ARRAY[]::text[],
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.customers (
  profile_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.professionals (
  profile_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  badge_status text NOT NULL DEFAULT 'none'
    CHECK (badge_status IN ('none', 'pending', 'assigned')),
  badge_assigned_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT professionals_badge_timestamp_check CHECK (
    (badge_status = 'assigned' AND badge_assigned_at IS NOT NULL)
    OR (badge_status IN ('none', 'pending') AND badge_assigned_at IS NULL)
  )
);

CREATE TABLE public.account_controls (
  profile_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  is_disabled boolean NOT NULL DEFAULT false,
  disabled_at timestamptz,
  disabled_by uuid REFERENCES public.profiles(id) ON DELETE RESTRICT,
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT account_controls_disabled_metadata_check CHECK (
    (is_disabled AND disabled_at IS NOT NULL AND disabled_by IS NOT NULL)
    OR
    (NOT is_disabled AND disabled_at IS NULL AND disabled_by IS NULL)
  )
);

CREATE TABLE public.service_categories (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name text NOT NULL UNIQUE,
  parent_id bigint REFERENCES public.service_categories(id) ON DELETE RESTRICT,
  sort_order integer NOT NULL DEFAULT 0
);

-- These are the existing app categories/subcategories, not sample production users or orders.
INSERT INTO public.service_categories (name, parent_id, sort_order) VALUES
  ('Cleaning', NULL, 1),
  ('Plumbing', NULL, 2),
  ('Electrical', NULL, 3),
  ('Carpentry', NULL, 4),
  ('Painting', NULL, 5);
INSERT INTO public.service_categories (name, parent_id, sort_order)
SELECT child.name, parent.id, child.sort_order
FROM (VALUES
  ('Cleaning', 'House Cleaning', 1),
  ('Cleaning', 'Carpet Cleaning', 2),
  ('Cleaning', 'Window Cleaning', 3),
  ('Plumbing', 'Leak Repair', 1),
  ('Plumbing', 'Drain Cleaning', 2),
  ('Plumbing', 'Pipe Installation', 3),
  ('Electrical', 'Wiring', 1),
  ('Electrical', 'Light Installation', 2),
  ('Electrical', 'Fan Repair', 3),
  ('Carpentry', 'Furniture Making', 1),
  ('Carpentry', 'Door Repair', 2),
  ('Carpentry', 'Custom Shelves', 3),
  ('Painting', 'Interior Painting', 1),
  ('Painting', 'Exterior Painting', 2),
  ('Painting', 'Wallpaper Installation', 3)
) AS child(parent_name, name, sort_order)
JOIN public.service_categories AS parent ON parent.name = child.parent_name;

CREATE TABLE public.services (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id uuid NOT NULL REFERENCES public.professionals(profile_id) ON DELETE RESTRICT,
  category_id bigint REFERENCES public.service_categories(id) ON DELETE RESTRICT,
  category_name text NOT NULL,
  service_name text NOT NULL,
  price numeric(12,2),
  currency_code char(3) NOT NULL DEFAULT 'USD' CHECK (currency_code = 'USD'),
  unit text,
  image_urls text[] NOT NULL DEFAULT ARRAY[]::text[],
  video_url text,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id uuid NOT NULL REFERENCES public.customers(profile_id) ON DELETE RESTRICT,
  professional_id uuid REFERENCES public.professionals(profile_id) ON DELETE RESTRICT,
  service_id uuid REFERENCES public.services(id) ON DELETE SET NULL,
  category_name text NOT NULL,
  service_name text NOT NULL,
  order_type text NOT NULL CHECK (order_type IN ('customer_post', 'customer_request')),
  status text NOT NULL CHECK (status IN ('waiting', 'pending', 'assigned', 'completed', 'cancelled')),
  price_offer numeric(12,2),
  currency_code char(3) NOT NULL DEFAULT 'USD' CHECK (currency_code = 'USD'),
  description text,
  service_date date,
  service_time text,
  service_datetime timestamptz,
  location jsonb,
  client_location jsonb,
  notification_read boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT orders_professional_status_consistency_check CHECK (
    (status NOT IN ('assigned', 'completed') OR professional_id IS NOT NULL)
    AND
    (status NOT IN ('waiting', 'pending') OR professional_id IS NULL)
  )
);

CREATE TABLE public.order_applications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL REFERENCES public.orders(id) ON DELETE RESTRICT,
  professional_id uuid NOT NULL REFERENCES public.professionals(profile_id) ON DELETE RESTRICT,
  price_offer numeric(12,2),
  currency_code char(3) NOT NULL DEFAULT 'USD' CHECK (currency_code = 'USD'),
  message text,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.reviews (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL UNIQUE REFERENCES public.orders(id) ON DELETE RESTRICT,
  customer_id uuid NOT NULL REFERENCES public.customers(profile_id) ON DELETE RESTRICT,
  professional_id uuid NOT NULL REFERENCES public.professionals(profile_id) ON DELETE RESTRICT,
  rating smallint NOT NULL CHECK (rating BETWEEN 1 AND 5),
  review_text text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT reviews_text_not_blank CHECK (review_text ~ '[^[:space:]]')
);

CREATE TABLE public.reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  reported_profile_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  reason text NOT NULL,
  details text,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'reviewed', 'resolved')),
  created_at timestamptz NOT NULL DEFAULT now(),
  reviewed_by uuid REFERENCES public.profiles(id) ON DELETE RESTRICT,
  reviewed_at timestamptz,
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT reports_not_self_check CHECK (reporter_id <> reported_profile_id),
  CONSTRAINT reports_review_metadata_check CHECK (
    (status = 'pending' AND reviewed_by IS NULL AND reviewed_at IS NULL)
    OR
    (status IN ('reviewed', 'resolved') AND reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)
  )
);

CREATE TABLE public.professional_badge_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id uuid NOT NULL REFERENCES public.professionals(profile_id) ON DELETE RESTRICT,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'assigned', 'rejected')),
  requested_at timestamptz NOT NULL DEFAULT now(),
  assigned_at timestamptz,
  rejected_at timestamptz,
  reviewed_by uuid REFERENCES public.profiles(id) ON DELETE RESTRICT,
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT badge_request_decision_metadata_check CHECK (
    (status = 'pending' AND assigned_at IS NULL AND rejected_at IS NULL AND reviewed_by IS NULL)
    OR
    (status = 'assigned' AND assigned_at IS NOT NULL AND rejected_at IS NULL AND reviewed_by IS NOT NULL)
    OR
    (status = 'rejected' AND assigned_at IS NULL AND rejected_at IS NOT NULL AND reviewed_by IS NOT NULL)
  )
);

CREATE TABLE public.professional_verifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id uuid NOT NULL REFERENCES public.professionals(profile_id) ON DELETE RESTRICT,
  cnic_ciphertext bytea NOT NULL,
  cnic_nonce bytea NOT NULL,
  encryption_key_version text NOT NULL,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  submitted_at timestamptz NOT NULL DEFAULT now(),
  reviewed_at timestamptz,
  reviewed_by uuid REFERENCES public.profiles(id) ON DELETE RESTRICT,
  rejection_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT professional_verifications_nonce_length_check CHECK (octet_length(cnic_nonce) = 12),
  CONSTRAINT professional_verifications_review_metadata_check CHECK (
    (status = 'pending' AND reviewed_at IS NULL AND reviewed_by IS NULL)
    OR
    (status = 'approved' AND reviewed_at IS NOT NULL AND reviewed_by IS NOT NULL AND rejection_reason IS NULL)
    OR
    (status = 'rejected' AND reviewed_at IS NOT NULL AND reviewed_by IS NOT NULL)
  ),
  CONSTRAINT professional_verifications_rejection_reason_check CHECK (
    rejection_reason IS NULL OR status = 'rejected'
  )
);

CREATE TABLE public.warnings (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  professional_id uuid NOT NULL REFERENCES public.professionals(profile_id) ON DELETE RESTRICT,
  message text NOT NULL,
  sent_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  report_id uuid REFERENCES public.reports(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  dismissed_at timestamptz
);

CREATE TABLE public.notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  title text,
  message text NOT NULL,
  type text,
  order_id uuid REFERENCES public.orders(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  read_at timestamptz
);

CREATE TABLE public.order_activity (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL REFERENCES public.orders(id) ON DELETE RESTRICT,
  actor_profile_id uuid REFERENCES public.profiles(id) ON DELETE RESTRICT,
  actor_type text NOT NULL CHECK (actor_type IN ('user', 'system')),
  event_type text NOT NULL CHECK (event_type IN (
    'order_created', 'professional_applied', 'application_accepted',
    'order_assigned', 'order_cancelled', 'order_restored', 'order_completed'
  )),
  occurred_at timestamptz NOT NULL DEFAULT now(),
  details jsonb NOT NULL DEFAULT '{}'::jsonb,
  CONSTRAINT order_activity_actor_consistency_check CHECK (
    (actor_type = 'system' AND actor_profile_id IS NULL)
    OR
    (actor_type = 'user' AND actor_profile_id IS NOT NULL)
  )
);

CREATE TABLE public.admin_audit_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  action text NOT NULL CHECK (action IN (
    'account_disabled', 'account_enabled', 'warning_issued',
    'verification_approved', 'verification_rejected',
    'badge_assigned', 'badge_rejected', 'report_moderated',
    'other_admin_action'
  )),
  affected_table text NOT NULL,
  affected_record_id uuid,
  occurred_at timestamptz NOT NULL DEFAULT now(),
  before_data jsonb,
  after_data jsonb,
  details jsonb NOT NULL DEFAULT '{}'::jsonb
);

-- Customer address book and saved services used by the current frontend.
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
  ('default_currency', to_jsonb('USD'::text), 'Currency used for displayed service prices'),
  ('support_email', to_jsonb('support@servo.example'::text), 'Customer support email');

-- Indexes
CREATE INDEX profiles_role_created_at_idx ON public.profiles (role, created_at);
CREATE INDEX professionals_badge_status_idx ON public.professionals (badge_status);
CREATE INDEX service_categories_parent_sort_idx ON public.service_categories (parent_id, sort_order);
CREATE INDEX services_professional_created_idx ON public.services (professional_id, created_at DESC);
CREATE INDEX services_active_created_idx ON public.services (is_active, created_at DESC);
CREATE INDEX services_category_id_idx ON public.services (category_id);
CREATE INDEX services_category_service_idx ON public.services (category_name, service_name);
CREATE INDEX orders_customer_created_idx ON public.orders (customer_id, created_at DESC);
CREATE INDEX orders_professional_created_idx ON public.orders (professional_id, created_at DESC);
CREATE INDEX orders_status_created_idx ON public.orders (status, created_at DESC);
CREATE INDEX orders_type_status_idx ON public.orders (order_type, status);
CREATE INDEX orders_service_date_idx ON public.orders (service_date);
CREATE INDEX orders_category_status_idx ON public.orders (category_name, status);
CREATE INDEX order_applications_order_status_idx ON public.order_applications (order_id, status);
CREATE INDEX order_applications_professional_created_idx ON public.order_applications (professional_id, created_at DESC);
CREATE UNIQUE INDEX order_applications_one_active_per_professional
  ON public.order_applications (order_id, professional_id)
  WHERE status IN ('pending', 'accepted');
CREATE UNIQUE INDEX order_applications_one_accepted_per_order
  ON public.order_applications (order_id)
  WHERE status = 'accepted';
CREATE INDEX reviews_professional_created_idx ON public.reviews (professional_id, created_at DESC);
CREATE INDEX reviews_customer_created_idx ON public.reviews (customer_id, created_at DESC);
CREATE INDEX reports_target_created_idx ON public.reports (reported_profile_id, created_at DESC);
CREATE INDEX reports_reporter_created_idx ON public.reports (reporter_id, created_at DESC);
CREATE INDEX reports_status_created_idx ON public.reports (status, created_at DESC);
CREATE INDEX badge_requests_status_requested_idx ON public.professional_badge_requests (status, requested_at);
CREATE INDEX badge_requests_professional_requested_idx ON public.professional_badge_requests (professional_id, requested_at DESC);
CREATE UNIQUE INDEX professional_badge_one_pending_request
  ON public.professional_badge_requests (professional_id)
  WHERE status = 'pending';
CREATE UNIQUE INDEX professional_verifications_key_nonce_unique
  ON public.professional_verifications (encryption_key_version, cnic_nonce);
CREATE INDEX professional_verifications_professional_submitted_idx
  ON public.professional_verifications (professional_id, submitted_at DESC);
CREATE INDEX professional_verifications_status_submitted_idx
  ON public.professional_verifications (status, submitted_at);
CREATE UNIQUE INDEX professional_verifications_one_pending
  ON public.professional_verifications (professional_id)
  WHERE status = 'pending';
CREATE INDEX warnings_professional_created_idx ON public.warnings (professional_id, created_at DESC);
CREATE INDEX warnings_report_id_idx ON public.warnings (report_id);
CREATE INDEX notifications_recipient_created_idx ON public.notifications (recipient_id, created_at DESC);
CREATE INDEX notifications_order_id_idx ON public.notifications (order_id);
CREATE INDEX notifications_recipient_unread_idx
  ON public.notifications (recipient_id, created_at DESC)
  WHERE read_at IS NULL;
CREATE INDEX order_activity_order_time_idx ON public.order_activity (order_id, occurred_at);
CREATE INDEX order_activity_actor_time_idx ON public.order_activity (actor_profile_id, occurred_at DESC);
CREATE INDEX order_activity_type_time_idx ON public.order_activity (event_type, occurred_at DESC);
CREATE INDEX admin_audit_admin_time_idx ON public.admin_audit_log (admin_id, occurred_at DESC);
CREATE INDEX admin_audit_target_time_idx
  ON public.admin_audit_log (affected_table, affected_record_id, occurred_at DESC);
CREATE INDEX admin_audit_action_time_idx ON public.admin_audit_log (action, occurred_at DESC);

-- Updated-at trigger shared by mutable tables.
CREATE OR REPLACE FUNCTION private.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at := statement_timestamp();
  RETURN NEW;
END;
$$;

CREATE TRIGGER profiles_set_updated_at BEFORE UPDATE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();
CREATE TRIGGER professionals_set_updated_at BEFORE UPDATE ON public.professionals
FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();
CREATE TRIGGER account_controls_set_updated_at BEFORE UPDATE ON public.account_controls
FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();
CREATE TRIGGER services_set_updated_at BEFORE UPDATE ON public.services
FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();
CREATE TRIGGER profile_addresses_set_updated_at BEFORE UPDATE ON public.profile_addresses
FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();
CREATE TRIGGER orders_set_updated_at BEFORE UPDATE ON public.orders
FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();
CREATE TRIGGER order_applications_set_updated_at BEFORE UPDATE ON public.order_applications
FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();
CREATE TRIGGER reports_set_updated_at BEFORE UPDATE ON public.reports
FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();
CREATE TRIGGER badge_requests_set_updated_at BEFORE UPDATE ON public.professional_badge_requests
FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();
CREATE TRIGGER professional_verifications_set_updated_at BEFORE UPDATE ON public.professional_verifications
FOR EACH ROW EXECUTE FUNCTION private.set_updated_at();

-- Role and account helpers. These read only trusted database state.
CREATE OR REPLACE FUNCTION private.current_profile_role()
RETURNS text
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p.role
  FROM public.profiles AS p
  JOIN public.account_controls AS ac ON ac.profile_id = p.id
  WHERE p.id = auth.uid() AND NOT ac.is_disabled
$$;

CREATE OR REPLACE FUNCTION private.is_active_profile(p_profile_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles AS p
    JOIN public.account_controls AS ac ON ac.profile_id = p.id
    WHERE p.id = p_profile_id AND NOT ac.is_disabled
  )
$$;

CREATE OR REPLACE FUNCTION private.is_active()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$ SELECT private.is_active_profile(auth.uid()) $$;

CREATE OR REPLACE FUNCTION private.is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$ SELECT private.current_profile_role() = 'admin' $$;

CREATE OR REPLACE FUNCTION private.has_role(p_role text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$ SELECT private.current_profile_role() = p_role $$;

-- Definer relationship checks avoid recursive RLS subqueries between orders and applications.
CREATE OR REPLACE FUNCTION private.user_owns_order(p_order_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT private.is_active() AND EXISTS (SELECT 1 FROM public.orders AS o
    WHERE o.id = p_order_id AND o.customer_id = auth.uid())
$$;

CREATE OR REPLACE FUNCTION private.user_has_application(p_order_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT private.is_active() AND EXISTS (SELECT 1 FROM public.order_applications AS oa
    WHERE oa.order_id = p_order_id AND oa.professional_id = auth.uid())
$$;

-- A deferred constraint trigger enforces exactly one correct role extension.
CREATE OR REPLACE FUNCTION private.assert_role_extension_consistency()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_profile_id uuid;
  v_role text;
  v_customer_count integer;
  v_professional_count integer;
  v_control_count integer;
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF TG_TABLE_NAME = 'profiles' THEN
      v_profile_id := OLD.id;
    ELSE
      v_profile_id := OLD.profile_id;
    END IF;
  ELSE
    IF TG_TABLE_NAME = 'profiles' THEN
      v_profile_id := NEW.id;
    ELSE
      v_profile_id := NEW.profile_id;
    END IF;
  END IF;

  SELECT p.role INTO v_role FROM public.profiles AS p WHERE p.id = v_profile_id;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;

  SELECT count(*) INTO v_customer_count FROM public.customers AS c WHERE c.profile_id = v_profile_id;
  SELECT count(*) INTO v_professional_count FROM public.professionals AS pr WHERE pr.profile_id = v_profile_id;
  SELECT count(*) INTO v_control_count FROM public.account_controls AS ac WHERE ac.profile_id = v_profile_id;

  IF v_control_count <> 1
    OR (v_role = 'customer' AND (v_customer_count <> 1 OR v_professional_count <> 0))
    OR (v_role = 'professional' AND (v_customer_count <> 0 OR v_professional_count <> 1))
    OR (v_role = 'admin' AND (v_customer_count <> 0 OR v_professional_count <> 0)) THEN
    RAISE EXCEPTION 'Role extension mismatch for profile %', v_profile_id
      USING ERRCODE = '23514';
  END IF;
  RETURN NULL;
END;
$$;

CREATE CONSTRAINT TRIGGER profiles_role_extension_check
AFTER INSERT OR UPDATE OR DELETE ON public.profiles
DEFERRABLE INITIALLY DEFERRED FOR EACH ROW
EXECUTE FUNCTION private.assert_role_extension_consistency();
CREATE CONSTRAINT TRIGGER customers_role_extension_check
AFTER INSERT OR UPDATE OR DELETE ON public.customers
DEFERRABLE INITIALLY DEFERRED FOR EACH ROW
EXECUTE FUNCTION private.assert_role_extension_consistency();
CREATE CONSTRAINT TRIGGER professionals_role_extension_check
AFTER INSERT OR UPDATE OR DELETE ON public.professionals
DEFERRABLE INITIALLY DEFERRED FOR EACH ROW
EXECUTE FUNCTION private.assert_role_extension_consistency();
CREATE CONSTRAINT TRIGGER account_controls_profile_check
AFTER INSERT OR UPDATE OR DELETE ON public.account_controls
DEFERRABLE INITIALLY DEFERRED FOR EACH ROW
EXECUTE FUNCTION private.assert_role_extension_consistency();

-- New public signups may choose customer/professional only. Admins are provisioned separately.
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

  INSERT INTO public.profiles (id, role, name, whatsapp)
  VALUES (NEW.id, v_role,
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'name'), ''),
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'whatsapp'), ''));
  INSERT INTO public.account_controls (profile_id) VALUES (NEW.id);
  IF v_role = 'customer' THEN
    INSERT INTO public.customers (profile_id) VALUES (NEW.id);
  ELSE
    INSERT INTO public.professionals (profile_id) VALUES (NEW.id);
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER on_auth_user_created_servo
AFTER INSERT ON auth.users
FOR EACH ROW EXECUTE FUNCTION private.handle_new_auth_user();

-- This provisioning endpoint is callable only with a server-side Supabase secret/service role.
CREATE OR REPLACE FUNCTION public.provision_admin_profile(p_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM auth.users AS u WHERE u.id = p_user_id) THEN
    RAISE EXCEPTION 'Auth user not found' USING ERRCODE = 'P0002';
  END IF;

  UPDATE public.profiles SET role = 'admin' WHERE id = p_user_id;
  IF NOT FOUND THEN
    INSERT INTO public.profiles (id, role) VALUES (p_user_id, 'admin');
  END IF;
  DELETE FROM public.customers WHERE profile_id = p_user_id;
  DELETE FROM public.professionals WHERE profile_id = p_user_id;
  INSERT INTO public.account_controls (profile_id) VALUES (p_user_id)
    ON CONFLICT (profile_id) DO NOTHING;
END;
$$;

-- Internal append-only writers derive actors from the verified request JWT.
CREATE OR REPLACE FUNCTION private.record_order_activity(
  p_order_id uuid, p_event_type text, p_details jsonb DEFAULT '{}'::jsonb
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_actor uuid := auth.uid();
BEGIN
  INSERT INTO public.order_activity (order_id, actor_profile_id, actor_type, event_type, details)
  VALUES (
    p_order_id, v_actor, CASE WHEN v_actor IS NULL THEN 'system' ELSE 'user' END,
    p_event_type, COALESCE(p_details, '{}'::jsonb)
  );
END;
$$;

CREATE OR REPLACE FUNCTION private.record_order_created()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  PERFORM private.record_order_activity(NEW.id, 'order_created',
    jsonb_build_object('order_type', NEW.order_type));
  RETURN NEW;
END;
$$;
CREATE TRIGGER orders_record_created
AFTER INSERT ON public.orders
FOR EACH ROW EXECUTE FUNCTION private.record_order_created();

CREATE OR REPLACE FUNCTION private.write_admin_audit(
  p_action text, p_table text, p_record_id uuid,
  p_before jsonb DEFAULT NULL, p_after jsonb DEFAULT NULL,
  p_details jsonb DEFAULT '{}'::jsonb
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_admin() OR auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;
  INSERT INTO public.admin_audit_log
    (admin_id, action, affected_table, affected_record_id, before_data, after_data, details)
  VALUES
    (auth.uid(), p_action, p_table, p_record_id, p_before, p_after, COALESCE(p_details, '{}'::jsonb));
END;
$$;

-- Used only by the trusted account-disable backend after it validates the caller's JWT.
CREATE OR REPLACE FUNCTION private.write_admin_audit_for_admin(
  p_admin_id uuid, p_action text, p_table text, p_record_id uuid,
  p_before jsonb DEFAULT NULL, p_after jsonb DEFAULT NULL,
  p_details jsonb DEFAULT '{}'::jsonb
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles AS p
    JOIN public.account_controls AS ac ON ac.profile_id = p.id
    WHERE p.id = p_admin_id AND p.role = 'admin' AND NOT ac.is_disabled
  ) THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;
  INSERT INTO public.admin_audit_log
    (admin_id, action, affected_table, affected_record_id, before_data, after_data, details)
  VALUES
    (p_admin_id, p_action, p_table, p_record_id, p_before, p_after, COALESCE(p_details, '{}'::jsonb));
END;
$$;

CREATE OR REPLACE FUNCTION private.insert_notification(
  p_recipient_id uuid, p_message text, p_order_id uuid DEFAULT NULL,
  p_title text DEFAULT NULL, p_type text DEFAULT NULL
)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  INSERT INTO public.notifications (recipient_id, title, message, type, order_id)
  VALUES (p_recipient_id, p_title, p_message, p_type, p_order_id)
$$;

CREATE OR REPLACE FUNCTION private.reject_mutation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  RAISE EXCEPTION 'Rows in % are append-only', TG_TABLE_NAME USING ERRCODE = '55000';
END;
$$;
CREATE TRIGGER order_activity_no_update_delete
BEFORE UPDATE OR DELETE ON public.order_activity
FOR EACH ROW EXECUTE FUNCTION private.reject_mutation();
CREATE TRIGGER admin_audit_no_update_delete
BEFORE UPDATE OR DELETE ON public.admin_audit_log
FOR EACH ROW EXECUTE FUNCTION private.reject_mutation();

-- Customer-post insert policy is deliberately narrow; all other order mutations use RPCs.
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
  IF NOT FOUND OR NOT private.is_active_profile(v_service.professional_id) THEN
    RAISE EXCEPTION 'Active service not found' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.orders (
    customer_id, professional_id, service_id, category_name, service_name,
    order_type, status, price_offer, currency_code, description,
    service_date, service_time, location
  ) VALUES (
    auth.uid(), v_service.professional_id, v_service.id, v_service.category_name,
    v_service.service_name, 'customer_request', 'assigned', p_price_offer,
    'USD', p_description, p_service_date, p_service_time, p_location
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

  INSERT INTO public.order_applications (order_id, professional_id, price_offer, currency_code, message)
  VALUES (p_order_id, auth.uid(), p_price_offer, 'USD', p_message)
  RETURNING id INTO v_application_id;
  PERFORM private.record_order_activity(p_order_id, 'professional_applied',
    jsonb_build_object('application_id', v_application_id));
  PERFORM private.insert_notification(v_order.customer_id,
    'A professional applied to your service request', p_order_id,
    'New application', 'professional_applied');
  RETURN v_application_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.accept_order_application(
  p_order_id uuid, p_application_id uuid, p_client_location jsonb
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_application public.order_applications%ROWTYPE;
  v_closed_ids uuid[];
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.customer_id <> auth.uid()
    OR v_order.order_type <> 'customer_post'
    OR v_order.status NOT IN ('waiting', 'pending') THEN
    RAISE EXCEPTION 'Order cannot accept an application' USING ERRCODE = '55000';
  END IF;
  IF p_client_location IS NULL OR jsonb_typeof(p_client_location) <> 'object'
    OR NOT (p_client_location ?& ARRAY['address', 'lat', 'lng']) THEN
    RAISE EXCEPTION 'Client location must include address, latitude, and longitude'
      USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_application FROM public.order_applications
    WHERE id = p_application_id AND order_id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_application.status <> 'pending' THEN
    RAISE EXCEPTION 'Pending application not found' USING ERRCODE = '55000';
  END IF;

  SELECT COALESCE(array_agg(id), ARRAY[]::uuid[]) INTO v_closed_ids
  FROM public.order_applications
  WHERE order_id = p_order_id AND status = 'pending' AND id <> p_application_id;

  UPDATE public.order_applications SET status = 'cancelled'
  WHERE order_id = p_order_id AND status = 'pending' AND id <> p_application_id;
  UPDATE public.order_applications SET status = 'accepted'
  WHERE id = p_application_id;
  UPDATE public.orders SET status = 'assigned', professional_id = v_application.professional_id,
    client_location = p_client_location WHERE id = p_order_id;

  PERFORM private.record_order_activity(p_order_id, 'application_accepted',
    jsonb_build_object('application_id', p_application_id, 'closed_pending_application_ids', v_closed_ids));
  PERFORM private.record_order_activity(p_order_id, 'order_assigned',
    jsonb_build_object('professional_id', v_application.professional_id));
  PERFORM private.insert_notification(v_application.professional_id,
    'Your application was accepted', p_order_id, 'Application accepted', 'application_accepted');
END;
$$;

CREATE OR REPLACE FUNCTION public.cancel_assigned_order(p_order_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_cancelled_count integer;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.professional_id <> auth.uid() OR v_order.status <> 'assigned' THEN
    RAISE EXCEPTION 'Assigned order not found' USING ERRCODE = '42501';
  END IF;

  UPDATE public.order_applications SET status = 'cancelled'
  WHERE order_id = p_order_id AND status IN ('pending', 'accepted');
  GET DIAGNOSTICS v_cancelled_count = ROW_COUNT;
  UPDATE public.orders SET status = 'cancelled' WHERE id = p_order_id;
  PERFORM private.record_order_activity(p_order_id, 'order_cancelled',
    jsonb_build_object('reason', 'professional_cancelled', 'applications_closed', v_cancelled_count));
  PERFORM private.insert_notification(v_order.customer_id,
    'Your order for ' || v_order.service_name || ' was cancelled', p_order_id,
    'Order cancelled', 'order_cancelled');
END;
$$;

CREATE OR REPLACE FUNCTION public.restore_order(p_order_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.customer_id <> auth.uid() OR v_order.status <> 'cancelled' THEN
    RAISE EXCEPTION 'Cancelled order not found' USING ERRCODE = '42501';
  END IF;
  UPDATE public.orders SET status = 'pending', order_type = 'customer_post',
    professional_id = NULL, client_location = NULL WHERE id = p_order_id;
  -- Cancelled application rows remain as history. New applications create new rows.
  PERFORM private.record_order_activity(p_order_id, 'order_restored', '{}'::jsonb);
END;
$$;

CREATE OR REPLACE FUNCTION public.complete_order(p_order_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;
  UPDATE public.orders SET status = 'completed'
  WHERE id = p_order_id AND customer_id = auth.uid() AND status = 'assigned'
    AND professional_id IS NOT NULL;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Assigned order not found' USING ERRCODE = '55000';
  END IF;
  PERFORM private.record_order_activity(p_order_id, 'order_completed', '{}'::jsonb);
END;
$$;

CREATE OR REPLACE FUNCTION public.submit_review(
  p_order_id uuid, p_rating smallint, p_review_text text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_review_id uuid;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;
  IF p_rating NOT BETWEEN 1 AND 5 OR p_review_text IS NULL
    OR p_review_text !~ '[^[:space:]]' THEN
    RAISE EXCEPTION 'Review rating or text is invalid' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.customer_id <> auth.uid() OR v_order.status <> 'completed'
    OR v_order.professional_id IS NULL THEN
    RAISE EXCEPTION 'Completed order owned by caller not found' USING ERRCODE = '42501';
  END IF;
  INSERT INTO public.reviews (order_id, customer_id, professional_id, rating, review_text)
  VALUES (v_order.id, v_order.customer_id, v_order.professional_id, p_rating, p_review_text)
  RETURNING id INTO v_review_id;
  RETURN v_review_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.submit_badge_request()
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_request_id uuid;
  v_badge_status text;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE = '42501';
  END IF;
  SELECT badge_status INTO v_badge_status FROM public.professionals
    WHERE profile_id = auth.uid() FOR UPDATE;
  IF v_badge_status <> 'none' THEN
    RAISE EXCEPTION 'Badge request is not available in current state' USING ERRCODE = '55000';
  END IF;
  INSERT INTO public.professional_badge_requests (professional_id, status)
  VALUES (auth.uid(), 'pending') RETURNING id INTO v_request_id;
  UPDATE public.professionals SET badge_status = 'pending', badge_assigned_at = NULL
    WHERE profile_id = auth.uid();
  RETURN v_request_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_decide_badge_request(
  p_request_id uuid, p_decision text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_request public.professional_badge_requests%ROWTYPE;
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;
  IF p_decision IS NULL OR p_decision NOT IN ('assigned', 'rejected') THEN
    RAISE EXCEPTION 'Decision must be assigned or rejected' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_request FROM public.professional_badge_requests
    WHERE id = p_request_id FOR UPDATE;
  IF NOT FOUND OR v_request.status <> 'pending' OR v_request.professional_id = auth.uid() THEN
    RAISE EXCEPTION 'Pending badge request not found or self-review attempted' USING ERRCODE = '42501';
  END IF;

  UPDATE public.professional_badge_requests SET status = p_decision,
    assigned_at = CASE WHEN p_decision = 'assigned' THEN now() END,
    rejected_at = CASE WHEN p_decision = 'rejected' THEN now() END,
    reviewed_by = auth.uid() WHERE id = p_request_id;
  UPDATE public.professionals SET badge_status =
    CASE WHEN p_decision = 'assigned' THEN 'assigned' ELSE 'none' END,
    badge_assigned_at = CASE WHEN p_decision = 'assigned' THEN now() ELSE NULL END
    WHERE profile_id = v_request.professional_id;
  PERFORM private.write_admin_audit(
    CASE WHEN p_decision = 'assigned' THEN 'badge_assigned' ELSE 'badge_rejected' END,
    'professional_badge_requests', p_request_id,
    jsonb_build_object('status', 'pending'),
    jsonb_build_object('status', p_decision), '{}');
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_review_verification(
  p_verification_id uuid, p_decision text, p_rejection_reason text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_verification public.professional_verifications%ROWTYPE;
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;
  IF p_decision IS NULL OR p_decision NOT IN ('approved', 'rejected') THEN
    RAISE EXCEPTION 'Decision must be approved or rejected' USING ERRCODE = '22023';
  END IF;
  IF p_decision = 'approved' AND p_rejection_reason IS NOT NULL THEN
    RAISE EXCEPTION 'Approval cannot include rejection reason' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_verification FROM public.professional_verifications
    WHERE id = p_verification_id FOR UPDATE;
  IF NOT FOUND OR v_verification.status <> 'pending'
    OR v_verification.professional_id = auth.uid() THEN
    RAISE EXCEPTION 'Pending verification not found or self-review attempted' USING ERRCODE = '42501';
  END IF;

  UPDATE public.professional_verifications SET status = p_decision,
    reviewed_at = now(), reviewed_by = auth.uid(),
    rejection_reason = CASE WHEN p_decision = 'rejected' THEN NULLIF(btrim(p_rejection_reason), '') END
    WHERE id = p_verification_id;
  PERFORM private.write_admin_audit(
    CASE WHEN p_decision = 'approved' THEN 'verification_approved' ELSE 'verification_rejected' END,
    'professional_verifications', p_verification_id,
    jsonb_build_object('status', 'pending'),
    jsonb_build_object('status', p_decision),
    jsonb_build_object('rejection_reason', CASE WHEN p_decision = 'rejected'
      THEN NULLIF(btrim(p_rejection_reason), '') ELSE NULL END));
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_moderate_report(
  p_report_id uuid, p_status text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_report public.reports%ROWTYPE;
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;
  IF p_status IS NULL OR p_status NOT IN ('reviewed', 'resolved') THEN
    RAISE EXCEPTION 'Invalid moderation status' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_report FROM public.reports WHERE id = p_report_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Report not found' USING ERRCODE = 'P0002'; END IF;
  UPDATE public.reports SET status = p_status, reviewed_by = auth.uid(), reviewed_at = now()
    WHERE id = p_report_id;
  PERFORM private.write_admin_audit('report_moderated', 'reports', p_report_id,
    jsonb_build_object('status', v_report.status), jsonb_build_object('status', p_status), '{}');
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_issue_warning(
  p_professional_id uuid, p_message text, p_report_id uuid DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_warning_id uuid;
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;
  IF length(btrim(COALESCE(p_message, ''))) = 0 THEN
    RAISE EXCEPTION 'Warning message is required' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.warnings (professional_id, message, sent_by, report_id)
  VALUES (p_professional_id, p_message, auth.uid(), p_report_id)
  RETURNING id INTO v_warning_id;
  PERFORM private.write_admin_audit('warning_issued', 'warnings', v_warning_id,
    NULL, jsonb_build_object('professional_id', p_professional_id, 'report_id', p_report_id), '{}');
  PERFORM private.insert_notification(p_professional_id, p_message, NULL, 'Account warning', 'warning');
  RETURN v_warning_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.dismiss_warning(p_warning_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE = '42501';
  END IF;
  UPDATE public.warnings SET dismissed_at = now()
    WHERE id = p_warning_id AND professional_id = auth.uid() AND dismissed_at IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'Warning not found' USING ERRCODE = 'P0002'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.backend_set_account_disabled(
  p_admin_id uuid, p_profile_id uuid, p_disabled boolean
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_old public.account_controls%ROWTYPE;
BEGIN
  IF p_disabled IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.profiles AS p
    JOIN public.account_controls AS ac ON ac.profile_id = p.id
    WHERE p.id = p_admin_id AND p.role = 'admin' AND NOT ac.is_disabled
  ) THEN
    RAISE EXCEPTION 'Active admin and explicit decision required' USING ERRCODE = '42501';
  END IF;
  IF p_profile_id = p_admin_id AND p_disabled THEN
    RAISE EXCEPTION 'Admin cannot disable the acting admin account' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_old FROM public.account_controls WHERE profile_id = p_profile_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Profile control row not found' USING ERRCODE = 'P0002'; END IF;
  UPDATE public.account_controls SET is_disabled = p_disabled,
    disabled_at = CASE WHEN p_disabled THEN now() END,
    disabled_by = CASE WHEN p_disabled THEN p_admin_id END
    WHERE profile_id = p_profile_id;
  PERFORM private.write_admin_audit_for_admin(p_admin_id,
    CASE WHEN p_disabled THEN 'account_disabled' ELSE 'account_enabled' END,
    'account_controls', p_profile_id,
    jsonb_build_object('is_disabled', v_old.is_disabled),
    jsonb_build_object('is_disabled', p_disabled),
    jsonb_build_object('auth_ban_sync_required', true));
END;
$$;

CREATE OR REPLACE FUNCTION public.get_own_verification_status()
RETURNS TABLE (
  verification_id uuid, status text, submitted_at timestamptz,
  reviewed_at timestamptz, rejection_reason text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT v.id, v.status, v.submitted_at, v.reviewed_at, v.rejection_reason
  FROM public.professional_verifications AS v
  WHERE private.is_active() AND private.has_role('professional')
    AND v.professional_id = auth.uid()
  ORDER BY v.submitted_at DESC
$$;

CREATE OR REPLACE FUNCTION public.admin_list_profiles()
RETURNS TABLE (
  profile_id uuid, role text, name text, email text,
  profile_image_url text, created_at timestamptz, is_disabled boolean
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_admin() THEN RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501'; END IF;
  RETURN QUERY
  SELECT p.id, p.role, p.name, u.email::text, p.profile_image_url, p.created_at, ac.is_disabled
  FROM public.profiles AS p
  JOIN auth.users AS u ON u.id = p.id
  JOIN public.account_controls AS ac ON ac.profile_id = p.id
  ORDER BY p.created_at DESC;
END;
$$;

-- Public projection is security-invoker; underlying RLS and column grants still apply.
CREATE VIEW public.public_profiles WITH (security_invoker = true) AS
SELECT p.id, p.role, p.name, p.whatsapp, p.profile_image_url, p.profile_images,
  p.created_at, pr.badge_status
FROM public.profiles AS p
LEFT JOIN public.professionals AS pr ON pr.profile_id = p.id
WHERE p.role IN ('customer', 'professional');

CREATE OR REPLACE FUNCTION public.admin_set_service_active(p_service_id uuid, p_is_active boolean)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_before jsonb;
BEGIN
  IF NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;
  SELECT jsonb_build_object('is_active', is_active) INTO v_before
    FROM public.services WHERE id = p_service_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Service not found' USING ERRCODE = 'P0002'; END IF;
  UPDATE public.services SET is_active = p_is_active WHERE id = p_service_id;
  PERFORM private.write_admin_audit('other_admin_action', 'services', p_service_id,
    v_before, jsonb_build_object('is_active', p_is_active), jsonb_build_object('action', 'service_visibility'));
END;
$$;

-- RLS
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.professionals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.account_controls ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.service_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.professional_badge_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.professional_verifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.warnings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_activity ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_audit_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profile_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.saved_services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.platform_settings ENABLE ROW LEVEL SECURITY;

CREATE POLICY profiles_select_active_public_or_self ON public.profiles
FOR SELECT TO authenticated
USING (private.is_active() AND (
  id = auth.uid() OR (role IN ('customer', 'professional') AND private.is_active_profile(id))
  OR private.is_admin()
));
CREATE POLICY profiles_update_self ON public.profiles
FOR UPDATE TO authenticated
USING (private.is_active() AND id = auth.uid())
WITH CHECK (private.is_active() AND id = auth.uid() AND role = private.current_profile_role());

CREATE POLICY customers_select_self_admin ON public.customers
FOR SELECT TO authenticated
USING (private.is_active() AND (profile_id = auth.uid() OR private.is_admin()));

CREATE POLICY professionals_select_active ON public.professionals
FOR SELECT TO authenticated
USING (private.is_active() AND (private.is_active_profile(profile_id) OR private.is_admin()));

CREATE POLICY categories_select_authenticated ON public.service_categories
FOR SELECT TO authenticated USING (private.is_active());

CREATE POLICY services_select_active ON public.services
FOR SELECT TO authenticated
USING (private.is_active() AND (private.is_admin() OR (is_active AND private.is_active_profile(professional_id))));
CREATE POLICY services_insert_own ON public.services
FOR INSERT TO authenticated
WITH CHECK (private.is_active() AND private.has_role('professional') AND professional_id = auth.uid());
CREATE POLICY services_update_own ON public.services
FOR UPDATE TO authenticated
USING (private.is_active() AND private.has_role('professional') AND professional_id = auth.uid())
WITH CHECK (private.is_active() AND private.has_role('professional') AND professional_id = auth.uid());
CREATE POLICY services_delete_own ON public.services
FOR DELETE TO authenticated
USING (private.is_active() AND private.has_role('professional') AND professional_id = auth.uid());

CREATE POLICY orders_select_authorized ON public.orders
FOR SELECT TO authenticated
USING (
  private.is_active() AND (
    customer_id = auth.uid()
    OR professional_id = auth.uid()
    OR private.is_admin()
    OR (private.has_role('professional') AND order_type = 'customer_post' AND status IN ('waiting', 'pending'))
    OR private.user_has_application(id)
  )
);
CREATE POLICY orders_insert_customer_post ON public.orders
FOR INSERT TO authenticated
WITH CHECK (
  private.is_active() AND private.has_role('customer')
  AND customer_id = auth.uid() AND professional_id IS NULL
  AND order_type = 'customer_post' AND status = 'waiting'
);
CREATE POLICY orders_update_notification_read ON public.orders
FOR UPDATE TO authenticated
USING (private.is_active() AND customer_id = auth.uid())
WITH CHECK (private.is_active() AND customer_id = auth.uid());

CREATE POLICY applications_select_authorized ON public.order_applications
FOR SELECT TO authenticated
USING (
  private.is_active() AND (
    professional_id = auth.uid() OR private.is_admin()
    OR private.user_owns_order(order_id)
  )
);

CREATE POLICY reviews_select_authenticated ON public.reviews
FOR SELECT TO authenticated USING (private.is_active());

CREATE POLICY reports_select_reporter_admin ON public.reports
FOR SELECT TO authenticated
USING (private.is_active() AND (reporter_id = auth.uid() OR private.is_admin()));
CREATE POLICY reports_insert_self ON public.reports
FOR INSERT TO authenticated
WITH CHECK (
  private.is_active() AND private.current_profile_role() IN ('customer', 'professional')
  AND reporter_id = auth.uid() AND status = 'pending'
  AND reviewed_by IS NULL AND reviewed_at IS NULL
);

CREATE POLICY badge_requests_select_owner_admin ON public.professional_badge_requests
FOR SELECT TO authenticated
USING (private.is_active() AND (professional_id = auth.uid() OR private.is_admin()));

-- No direct client policy or grant for professional_verifications.

CREATE POLICY warnings_select_owner_admin ON public.warnings
FOR SELECT TO authenticated
USING (private.is_active() AND (professional_id = auth.uid() OR private.is_admin()));

CREATE POLICY notifications_select_recipient_admin ON public.notifications
FOR SELECT TO authenticated
USING (private.is_active() AND (recipient_id = auth.uid() OR private.is_admin()));
CREATE POLICY notifications_mark_read ON public.notifications
FOR UPDATE TO authenticated
USING (private.is_active() AND recipient_id = auth.uid())
WITH CHECK (private.is_active() AND recipient_id = auth.uid());


CREATE POLICY order_activity_select_authorized ON public.order_activity
FOR SELECT TO authenticated
USING (
  private.is_active() AND (
    private.is_admin()
    OR private.user_owns_order(order_id)
    OR private.user_has_application(order_id)
    OR EXISTS (SELECT 1 FROM public.orders AS o
      WHERE o.id = order_id AND o.professional_id = auth.uid())
  )
);

CREATE POLICY admin_audit_select_admin ON public.admin_audit_log
FOR SELECT TO authenticated USING (private.is_active() AND private.is_admin());

CREATE POLICY profile_addresses_manage_own ON public.profile_addresses
FOR ALL TO authenticated
USING (private.is_active() AND profile_id = auth.uid())
WITH CHECK (private.is_active() AND profile_id = auth.uid() AND private.has_role('customer'));
CREATE POLICY saved_services_manage_own ON public.saved_services
FOR ALL TO authenticated
USING (private.is_active() AND profile_id = auth.uid())
WITH CHECK (private.is_active() AND profile_id = auth.uid() AND private.has_role('customer'));
CREATE POLICY platform_settings_admin_only ON public.platform_settings
FOR ALL TO authenticated
USING (private.is_active() AND private.is_admin())
WITH CHECK (private.is_active() AND private.is_admin());
CREATE POLICY services_admin_update ON public.services
FOR UPDATE TO authenticated
USING (private.is_active() AND private.is_admin())
WITH CHECK (private.is_active() AND private.is_admin());


-- Least-privilege grants. No client receives access to account_controls or verification ciphertext.
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC, anon, authenticated;
GRANT SELECT (id, role, name, whatsapp, profile_image_url, profile_images, created_at)
  ON public.profiles TO authenticated;
GRANT UPDATE (name, whatsapp, profile_image_url) ON public.profiles TO authenticated;
GRANT SELECT ON public.customers, public.professionals, public.service_categories,
  public.services, public.orders, public.order_applications, public.reviews,
  public.reports, public.professional_badge_requests, public.warnings,
  public.notifications, public.order_activity, public.admin_audit_log,
  public.profile_addresses, public.saved_services, public.platform_settings TO authenticated;
GRANT INSERT (professional_id, category_id, category_name, service_name, price,
  currency_code, unit, image_urls, video_url) ON public.services TO authenticated;
GRANT UPDATE (category_id, category_name, service_name, price,
  currency_code, unit, image_urls, video_url, is_active) ON public.services TO authenticated;
GRANT DELETE ON public.services TO authenticated;
GRANT INSERT (profile_id, label, address_line, city, region, postal_code, country, latitude, longitude, is_default)
  ON public.profile_addresses TO authenticated;
GRANT UPDATE (label, address_line, city, region, postal_code, country, latitude, longitude, is_default)
  ON public.profile_addresses TO authenticated;
GRANT DELETE ON public.profile_addresses TO authenticated;
GRANT INSERT (profile_id, service_id) ON public.saved_services TO authenticated;
GRANT DELETE ON public.saved_services TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.platform_settings TO authenticated;
GRANT INSERT (customer_id, category_name, service_name, order_type, status,
  price_offer, currency_code, description, service_date, service_time,
  service_datetime, location) ON public.orders TO authenticated;
GRANT INSERT (reporter_id, reported_profile_id, reason, details, status)
  ON public.reports TO authenticated;
GRANT UPDATE (notification_read) ON public.orders TO authenticated;
GRANT UPDATE (read_at) ON public.notifications TO authenticated;
GRANT SELECT ON public.public_profiles TO authenticated;
GRANT SELECT (profile_id, badge_status) ON public.professionals TO authenticated;
-- Trusted Edge Functions only: encrypted verification submission, review retrieval, and key rotation.
GRANT SELECT, INSERT, UPDATE ON public.professional_verifications TO service_role;

REVOKE ALL ON public.account_controls, public.professional_verifications FROM PUBLIC, anon, authenticated;
REVOKE INSERT, UPDATE, DELETE ON public.order_activity, public.admin_audit_log FROM PUBLIC, anon, authenticated;
REVOKE UPDATE, DELETE ON public.reviews, public.reports,
  public.professional_badge_requests, public.warnings FROM PUBLIC, anon, authenticated;

-- Grant helper execution for RLS expressions; private schema is not a PostgREST-exposed schema.
REVOKE ALL ON FUNCTION private.current_profile_role() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.is_active_profile(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.is_active() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.is_admin() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.has_role(text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION private.user_owns_order(uuid), private.user_has_application(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.current_profile_role(), private.is_active(), private.is_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION private.is_active_profile(uuid), private.has_role(text) TO authenticated;
GRANT EXECUTE ON FUNCTION private.user_owns_order(uuid), private.user_has_application(uuid) TO authenticated;

-- Public RPC grants. All definer functions use a fixed empty search_path and validate auth.uid().
REVOKE ALL ON FUNCTION public.provision_admin_profile(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.provision_admin_profile(uuid) TO service_role;
REVOKE ALL ON FUNCTION public.admin_set_service_active(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_service_active(uuid, boolean) TO authenticated;

REVOKE ALL ON FUNCTION public.create_direct_order(uuid, numeric, text, date, text, jsonb) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.submit_order_application(uuid, numeric, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.accept_order_application(uuid, uuid, jsonb) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.cancel_assigned_order(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.restore_order(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.complete_order(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.submit_review(uuid, smallint, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.submit_badge_request() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_decide_badge_request(uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_review_verification(uuid, text, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_moderate_report(uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_issue_warning(uuid, text, uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.dismiss_warning(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.backend_set_account_disabled(uuid, uuid, boolean) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_own_verification_status() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_list_profiles() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_direct_order(uuid, numeric, text, date, text, jsonb),
  public.submit_order_application(uuid, numeric, text),
  public.accept_order_application(uuid, uuid, jsonb),
  public.cancel_assigned_order(uuid), public.restore_order(uuid), public.complete_order(uuid),
  public.submit_review(uuid, smallint, text), public.submit_badge_request(),
  public.admin_decide_badge_request(uuid, text), public.admin_review_verification(uuid, text, text),
  public.admin_moderate_report(uuid, text), public.admin_issue_warning(uuid, text, uuid),
  public.dismiss_warning(uuid),
  public.get_own_verification_status(), public.admin_list_profiles()
TO authenticated;
GRANT EXECUTE ON FUNCTION public.backend_set_account_disabled(uuid, uuid, boolean) TO service_role;

REVOKE ALL ON FUNCTION private.set_updated_at(), private.assert_role_extension_consistency(),
  private.handle_new_auth_user(), private.record_order_activity(uuid, text, jsonb),
  private.record_order_created(), private.write_admin_audit(text, text, uuid, jsonb, jsonb, jsonb),
  private.write_admin_audit_for_admin(uuid, text, text, uuid, jsonb, jsonb, jsonb),
  private.insert_notification(uuid, text, uuid, text, text), private.reject_mutation()
FROM PUBLIC, anon, authenticated;

COMMIT;
