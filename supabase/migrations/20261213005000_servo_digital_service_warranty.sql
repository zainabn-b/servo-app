BEGIN;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS warranty_duration_days integer
  CHECK (warranty_duration_days IS NULL OR warranty_duration_days IN (7, 15, 30));

CREATE TABLE public.service_warranties (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL UNIQUE REFERENCES public.orders(id) ON DELETE RESTRICT,
  customer_id uuid NOT NULL REFERENCES public.customers(profile_id) ON DELETE RESTRICT,
  professional_id uuid NOT NULL REFERENCES public.professionals(profile_id) ON DELETE RESTRICT,
  service_date timestamptz NOT NULL,
  service_details text NOT NULL,
  duration_days integer NOT NULL CHECK (duration_days IN (7, 15, 30)),
  expires_at timestamptz NOT NULL,
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'expired', 'claim_approved')),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (expires_at > service_date)
);

CREATE TABLE public.warranty_claims (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  warranty_id uuid NOT NULL UNIQUE REFERENCES public.service_warranties(id) ON DELETE RESTRICT,
  customer_id uuid NOT NULL REFERENCES public.customers(profile_id) ON DELETE RESTRICT,
  details text NOT NULL CHECK (length(btrim(details)) BETWEEN 10 AND 2000),
  customer_confirms_same_problem boolean NOT NULL CHECK (customer_confirms_same_problem),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  created_at timestamptz NOT NULL DEFAULT now(),
  reviewed_by uuid REFERENCES public.profiles(id) ON DELETE RESTRICT,
  reviewed_at timestamptz,
  CONSTRAINT warranty_claim_review_metadata_check CHECK (
    (status = 'pending' AND reviewed_by IS NULL AND reviewed_at IS NULL)
    OR (status IN ('approved', 'rejected') AND reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)
  )
);

ALTER TABLE public.service_warranties ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.warranty_claims ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.service_warranties, public.warranty_claims FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.service_warranties, public.warranty_claims TO authenticated;

CREATE POLICY service_warranties_select_participants ON public.service_warranties
FOR SELECT TO authenticated
USING (
  private.is_active()
  AND (
    customer_id = auth.uid()
    OR professional_id = auth.uid()
    OR private.is_admin()
  )
);

CREATE POLICY warranty_claims_select_participants ON public.warranty_claims
FOR SELECT TO authenticated
USING (
  private.is_active()
  AND (
    customer_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM public.service_warranties AS w
      WHERE w.id = warranty_claims.warranty_id
        AND w.professional_id = auth.uid()
    )
    OR private.is_admin()
  )
);

CREATE VIEW public.service_warranties_with_status
WITH (security_invoker = true)
AS
SELECT
  w.id,
  w.order_id,
  w.customer_id,
  w.professional_id,
  w.service_date,
  w.service_details,
  w.duration_days,
  w.expires_at,
  CASE
    WHEN w.status = 'claim_approved' THEN 'Claim approved'
    WHEN EXISTS (
      SELECT 1 FROM public.warranty_claims AS c
      WHERE c.warranty_id = w.id AND c.status = 'pending'
    ) THEN 'Claim pending'
    WHEN w.expires_at <= now() OR w.status = 'expired' THEN 'Expired'
    ELSE 'Active'
  END AS status,
  w.created_at
FROM public.service_warranties AS w;

GRANT SELECT ON public.service_warranties_with_status TO authenticated;

CREATE OR REPLACE FUNCTION public.professional_set_warranty_duration(
  p_order_id uuid, p_duration_days integer
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE = '42501';
  END IF;
  IF p_duration_days IS NULL OR p_duration_days NOT IN (7, 15, 30) THEN
    RAISE EXCEPTION 'Warranty duration must be 7, 15, or 30 days' USING ERRCODE = '22023';
  END IF;
  UPDATE public.orders
  SET warranty_duration_days = p_duration_days
  WHERE id = p_order_id
    AND professional_id = auth.uid()
    AND status = 'assigned'
    AND NOT EXISTS (
      SELECT 1 FROM public.service_warranties AS w WHERE w.order_id = p_order_id
    );
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Verified assigned order not found or warranty already generated' USING ERRCODE = '55000';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.complete_order(p_order_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_completed_at timestamptz := clock_timestamp();
  v_warranty_id uuid;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.customer_id <> auth.uid() OR v_order.status <> 'assigned'
    OR v_order.professional_id IS NULL OR v_order.service_started_at IS NULL
    OR v_order.warranty_duration_days NOT IN (7, 15, 30)
    OR NOT EXISTS (
      SELECT 1 FROM public.technician_arrival_verifications AS v
      WHERE v.order_id = p_order_id
        AND v.customer_id = auth.uid()
        AND v.professional_id = v_order.professional_id
        AND v.verified_at IS NOT NULL
    ) THEN
    RAISE EXCEPTION 'Verify the technician and have them set a warranty before completion' USING ERRCODE = '55000';
  END IF;

  UPDATE public.orders SET status = 'completed'
  WHERE id = p_order_id AND status = 'assigned';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Assigned order not found' USING ERRCODE = '55000';
  END IF;

  INSERT INTO public.service_warranties
    (order_id, customer_id, professional_id, service_date, service_details,
     duration_days, expires_at, status)
  VALUES (
    p_order_id,
    v_order.customer_id,
    v_order.professional_id,
    v_completed_at,
    concat_ws(' — ', v_order.category_name, v_order.service_name,
      nullif(btrim(v_order.description), '')),
    v_order.warranty_duration_days,
    v_completed_at + make_interval(days => v_order.warranty_duration_days),
    'active'
  )
  ON CONFLICT (order_id) DO NOTHING
  RETURNING id INTO v_warranty_id;

  IF v_warranty_id IS NULL THEN
    RAISE EXCEPTION 'Warranty already exists for this order' USING ERRCODE = '55000';
  END IF;

  PERFORM private.record_order_activity(p_order_id, 'order_completed', '{}'::jsonb);
  PERFORM private.insert_notification(
    v_order.professional_id,
    'The customer confirmed completion. A ' || v_order.warranty_duration_days::text || '-day service warranty is available in history.',
    p_order_id,
    'Service completed',
    'warranty_created'
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.customer_submit_warranty_claim(
  p_warranty_id uuid, p_details text, p_same_problem boolean
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_warranty public.service_warranties%ROWTYPE;
  v_claim_id uuid;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_warranty FROM public.service_warranties
  WHERE id = p_warranty_id FOR UPDATE;
  IF NOT FOUND OR v_warranty.customer_id <> auth.uid()
    OR v_warranty.status <> 'active' OR v_warranty.expires_at <= now() THEN
    RAISE EXCEPTION 'Active warranty not found' USING ERRCODE = '42501';
  END IF;
  IF p_same_problem IS DISTINCT FROM TRUE
    OR p_details IS NULL OR length(btrim(p_details)) NOT BETWEEN 10 AND 2000 THEN
    RAISE EXCEPTION 'Confirm the same problem and provide at least 10 characters of detail' USING ERRCODE = '22023';
  END IF;
  INSERT INTO public.warranty_claims
    (warranty_id, customer_id, details, customer_confirms_same_problem)
  VALUES (p_warranty_id, auth.uid(), btrim(p_details), true)
  RETURNING id INTO v_claim_id;

  PERFORM private.insert_notification(
    v_warranty.professional_id,
    'A customer submitted a warranty claim for the same service issue.',
    (SELECT order_id FROM public.service_warranties WHERE id = p_warranty_id),
    'Warranty claim submitted',
    'warranty_claim'
  );
  RETURN v_claim_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_review_warranty_claim(
  p_claim_id uuid, p_decision text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_claim public.warranty_claims%ROWTYPE;
  v_warranty public.service_warranties%ROWTYPE;
BEGIN
  IF NOT private.is_active() OR NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;
  IF p_decision IS NULL OR p_decision NOT IN ('approved', 'rejected') THEN
    RAISE EXCEPTION 'Decision must be approved or rejected' USING ERRCODE = '22023';
  END IF;
  SELECT * INTO v_claim FROM public.warranty_claims WHERE id = p_claim_id FOR UPDATE;
  IF NOT FOUND OR v_claim.status <> 'pending' THEN
    RAISE EXCEPTION 'Pending warranty claim not found' USING ERRCODE = '55000';
  END IF;
  SELECT * INTO v_warranty FROM public.service_warranties
    WHERE id = v_claim.warranty_id FOR UPDATE;
  UPDATE public.warranty_claims
  SET status = p_decision, reviewed_by = auth.uid(), reviewed_at = now()
  WHERE id = p_claim_id;
  IF p_decision = 'approved' THEN
    UPDATE public.service_warranties SET status = 'claim_approved'
    WHERE id = v_warranty.id;
  END IF;
  PERFORM private.write_admin_audit(
    'other_admin_action', 'warranty_claims', p_claim_id, NULL,
    jsonb_build_object('status', p_decision), '{}'::jsonb
  );
  PERFORM private.insert_notification(
    v_claim.customer_id,
    'Your warranty claim was ' || p_decision || '.',
    v_warranty.order_id,
    'Warranty claim update',
    'warranty_claim_' || p_decision
  );
  PERFORM private.insert_notification(
    v_warranty.professional_id,
    'The warranty claim was ' || p_decision || '.',
    v_warranty.order_id,
    'Warranty claim update',
    'warranty_claim_' || p_decision
  );
END;
$$;

REVOKE ALL ON FUNCTION public.professional_set_warranty_duration(uuid, integer) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_submit_warranty_claim(uuid, text, boolean) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_review_warranty_claim(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.professional_set_warranty_duration(uuid, integer),
  public.customer_submit_warranty_claim(uuid, text, boolean),
  public.admin_review_warranty_claim(uuid, text) TO authenticated;

COMMIT;
