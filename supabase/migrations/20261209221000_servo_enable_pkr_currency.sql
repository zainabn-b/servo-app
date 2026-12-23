BEGIN;

DO $preflight$
BEGIN
  IF to_regclass('public.services') IS NULL
    OR to_regclass('public.orders') IS NULL
    OR to_regclass('public.order_applications') IS NULL
    OR to_regclass('public.platform_settings') IS NULL THEN
    RAISE EXCEPTION
      'Required ServO currency tables are missing; apply the existing schema migrations first';
  END IF;

  IF to_regprocedure(
      'public.create_direct_order(uuid,numeric,text,date,text,jsonb)'
    ) IS NULL
    OR to_regprocedure(
      'public.submit_order_application(uuid,numeric,text)'
    ) IS NULL THEN
    RAISE EXCEPTION
      'Required ServO currency RPCs are missing; inspect the installed schema before applying';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.services
    WHERE currency_code NOT IN ('USD', 'PKR')
  ) OR EXISTS (
    SELECT 1
    FROM public.orders
    WHERE currency_code NOT IN ('USD', 'PKR')
  ) OR EXISTS (
    SELECT 1
    FROM public.order_applications
    WHERE currency_code NOT IN ('USD', 'PKR')
  ) THEN
    RAISE EXCEPTION
      'Unexpected currency_code value found; inspect existing records before applying';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM pg_catalog.pg_constraint AS constraint_row
    WHERE constraint_row.contype = 'c'
      AND constraint_row.conrelid IN (
        'public.services'::regclass,
        'public.orders'::regclass,
        'public.order_applications'::regclass
      )
      AND pg_catalog.pg_get_constraintdef(constraint_row.oid) ILIKE '%currency_code%'
      AND constraint_row.conname NOT IN (
        'services_currency_code_check',
        'orders_currency_code_check',
        'order_applications_currency_code_check'
      )
  ) THEN
    RAISE EXCEPTION
      'Unexpected currency-related CHECK constraint found; inspect it before applying';
  END IF;
END;
$preflight$;

ALTER TABLE public.services
  ALTER COLUMN currency_code SET DEFAULT 'PKR';
ALTER TABLE public.orders
  ALTER COLUMN currency_code SET DEFAULT 'PKR';
ALTER TABLE public.order_applications
  ALTER COLUMN currency_code SET DEFAULT 'PKR';

ALTER TABLE public.services
  DROP CONSTRAINT IF EXISTS services_currency_code_check,
  ADD CONSTRAINT services_currency_code_check
    CHECK (currency_code IN ('USD', 'PKR'));
ALTER TABLE public.orders
  DROP CONSTRAINT IF EXISTS orders_currency_code_check,
  ADD CONSTRAINT orders_currency_code_check
    CHECK (currency_code IN ('USD', 'PKR'));
ALTER TABLE public.order_applications
  DROP CONSTRAINT IF EXISTS order_applications_currency_code_check,
  ADD CONSTRAINT order_applications_currency_code_check
    CHECK (currency_code IN ('USD', 'PKR'));

INSERT INTO public.platform_settings AS existing_setting (
  setting_key, setting_value, description
) VALUES (
  'default_currency',
  to_jsonb('PKR'::text),
  'Currency used for displayed service prices'
)
ON CONFLICT (setting_key) DO UPDATE
SET setting_value = EXCLUDED.setting_value,
    description = COALESCE(
      existing_setting.description,
      EXCLUDED.description
    ),
    updated_at = now();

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
