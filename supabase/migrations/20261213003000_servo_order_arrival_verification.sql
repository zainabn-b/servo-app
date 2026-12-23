BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS service_started_at timestamptz;

ALTER TABLE public.reports
  ADD COLUMN IF NOT EXISTS reported_order_id uuid
  REFERENCES public.orders(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS reports_reported_order_idx
  ON public.reports (reported_order_id)
  WHERE reported_order_id IS NOT NULL;

CREATE TABLE public.technician_arrival_verifications (
  order_id uuid PRIMARY KEY REFERENCES public.orders(id) ON DELETE RESTRICT,
  customer_id uuid NOT NULL REFERENCES public.customers(profile_id) ON DELETE RESTRICT,
  professional_id uuid NOT NULL REFERENCES public.professionals(profile_id) ON DELETE RESTRICT,
  otp_hash text NOT NULL,
  issued_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL,
  attempts integer NOT NULL DEFAULT 0 CHECK (attempts BETWEEN 0 AND 5),
  verified_at timestamptz,
  CHECK (expires_at > issued_at),
  CHECK (verified_at IS NULL OR verified_at <= expires_at)
);

ALTER TABLE public.technician_arrival_verifications ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.technician_arrival_verifications FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.technician_mark_arrived(p_order_id uuid)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_bytes bytea;
  v_value bigint;
  v_otp text;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.professional_id <> auth.uid() OR v_order.status <> 'assigned' THEN
    RAISE EXCEPTION 'Assigned order not found' USING ERRCODE = '42501';
  END IF;
  IF v_order.service_started_at IS NOT NULL THEN
    RAISE EXCEPTION 'Service has already started' USING ERRCODE = '55000';
  END IF;

  PERFORM 1 FROM public.technician_arrival_verifications
    WHERE order_id = p_order_id FOR UPDATE;
  IF FOUND AND EXISTS (
    SELECT 1 FROM public.technician_arrival_verifications
    WHERE order_id = p_order_id
      AND verified_at IS NULL
      AND issued_at > now() - interval '1 minute'
  ) THEN
    RAISE EXCEPTION 'Wait one minute before requesting another arrival code' USING ERRCODE = '55000';
  END IF;

  v_bytes := extensions.gen_random_bytes(4);
  v_value := get_byte(v_bytes, 0)::bigint * 16777216
    + get_byte(v_bytes, 1)::bigint * 65536
    + get_byte(v_bytes, 2)::bigint * 256
    + get_byte(v_bytes, 3)::bigint;
  v_otp := lpad((v_value % 1000000)::text, 6, '0');

  INSERT INTO public.technician_arrival_verifications
    (order_id, customer_id, professional_id, otp_hash, issued_at, expires_at, attempts, verified_at)
  VALUES (
    p_order_id, v_order.customer_id, auth.uid(),
    extensions.crypt(v_otp, extensions.gen_salt('bf', 8)),
    now(), now() + interval '10 minutes', 0, NULL
  )
  ON CONFLICT (order_id) DO UPDATE SET
    customer_id = EXCLUDED.customer_id,
    professional_id = EXCLUDED.professional_id,
    otp_hash = EXCLUDED.otp_hash,
    issued_at = EXCLUDED.issued_at,
    expires_at = EXCLUDED.expires_at,
    attempts = 0,
    verified_at = NULL;

  PERFORM private.insert_notification(
    v_order.customer_id,
    'Your assigned technician has arrived. Ask them to show their 6-digit arrival code, then enter it in the booking before service begins.',
    p_order_id,
    'Technician arrived — verify identity',
    'technician_arrived'
  );
  RETURN v_otp;
END;
$$;

CREATE OR REPLACE FUNCTION public.customer_verify_technician(
  p_order_id uuid, p_otp text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_verification public.technician_arrival_verifications%ROWTYPE;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.customer_id <> auth.uid() OR v_order.status <> 'assigned'
    OR v_order.professional_id IS NULL THEN
    RAISE EXCEPTION 'Assigned booking not found' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_verification FROM public.technician_arrival_verifications
    WHERE order_id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_verification.customer_id <> auth.uid()
    OR v_verification.professional_id <> v_order.professional_id THEN
    RETURN jsonb_build_object('verified', false, 'message', 'No active arrival code is available.');
  END IF;
  IF v_verification.verified_at IS NOT NULL THEN
    RETURN jsonb_build_object('verified', false, 'message', 'This code has already been used.');
  END IF;
  IF v_verification.expires_at <= now() OR v_verification.attempts >= 5 THEN
    RETURN jsonb_build_object('verified', false, 'message', 'This code expired. Ask the technician to issue a new code.');
  END IF;
  IF p_otp IS NULL OR p_otp !~ '^[0-9]{6}$'
    OR extensions.crypt(p_otp, v_verification.otp_hash) <> v_verification.otp_hash THEN
    UPDATE public.technician_arrival_verifications
    SET attempts = attempts + 1,
        expires_at = CASE WHEN attempts + 1 >= 5 THEN now() ELSE expires_at END
    WHERE order_id = p_order_id;
    RETURN jsonb_build_object(
      'verified', false,
      'attempts_remaining', greatest(0, 4 - v_verification.attempts),
      'message', CASE WHEN v_verification.attempts + 1 >= 5
        THEN 'Too many incorrect attempts. Ask the technician to issue a new code.'
        ELSE 'The code is incorrect.' END
    );
  END IF;

  UPDATE public.technician_arrival_verifications
    SET verified_at = now() WHERE order_id = p_order_id;
  UPDATE public.orders SET service_started_at = now()
    WHERE id = p_order_id AND service_started_at IS NULL;
  RETURN jsonb_build_object('verified', true, 'message', 'Technician verified. Service may start.');
END;
$$;

CREATE OR REPLACE FUNCTION public.customer_report_wrong_technician(
  p_order_id uuid, p_details text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_report_id uuid;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.customer_id <> auth.uid() OR v_order.status <> 'assigned'
    OR v_order.professional_id IS NULL THEN
    RAISE EXCEPTION 'Assigned booking not found' USING ERRCODE = '42501';
  END IF;
  IF p_details IS NULL OR length(btrim(p_details)) NOT BETWEEN 5 AND 2000 THEN
    RAISE EXCEPTION 'Please describe the identity concern' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.reports
    (reporter_id, reported_profile_id, reported_order_id, reason, details, status)
  VALUES (
    auth.uid(), v_order.professional_id, p_order_id,
    'Wrong technician identity', btrim(p_details), 'pending'
  ) RETURNING id INTO v_report_id;
  RETURN v_report_id;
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
  UPDATE public.orders AS o
  SET status = 'completed'
  WHERE o.id = p_order_id
    AND o.customer_id = auth.uid()
    AND o.status = 'assigned'
    AND o.professional_id IS NOT NULL
    AND o.service_started_at IS NOT NULL
    AND EXISTS (
      SELECT 1 FROM public.technician_arrival_verifications AS v
      WHERE v.order_id = o.id
        AND v.customer_id = auth.uid()
        AND v.professional_id = o.professional_id
        AND v.verified_at IS NOT NULL
    );
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Verify the assigned technician before completing the service' USING ERRCODE = '55000';
  END IF;
  PERFORM private.record_order_activity(p_order_id, 'order_completed', '{}'::jsonb);
END;
$$;

REVOKE ALL ON FUNCTION public.technician_mark_arrived(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_verify_technician(uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_report_wrong_technician(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.technician_mark_arrived(uuid),
  public.customer_verify_technician(uuid, text),
  public.customer_report_wrong_technician(uuid, text) TO authenticated;

COMMIT;
