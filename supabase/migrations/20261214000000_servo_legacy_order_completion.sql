BEGIN;

-- Freeze the legacy cutoff at deployment time. Orders created at or after this
-- timestamp can never receive the legacy completion exception.
CREATE TABLE public.servo_legacy_completion_policy (
  singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
  rollout_cutoff timestamptz NOT NULL DEFAULT transaction_timestamp()
);

INSERT INTO public.servo_legacy_completion_policy (singleton)
VALUES (true)
ON CONFLICT (singleton) DO NOTHING;

CREATE TABLE public.legacy_order_completion_approvals (
  order_id uuid PRIMARY KEY REFERENCES public.orders(id) ON DELETE RESTRICT,
  customer_id uuid NOT NULL REFERENCES public.customers(profile_id) ON DELETE RESTRICT,
  professional_id uuid NOT NULL REFERENCES public.professionals(profile_id) ON DELETE RESTRICT,
  approved_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  approval_reason text NOT NULL CHECK (length(btrim(approval_reason)) BETWEEN 20 AND 2000),
  approved_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  consumed_at timestamptz,
  consumed_by uuid REFERENCES public.profiles(id) ON DELETE RESTRICT,
  CHECK ((consumed_at IS NULL) = (consumed_by IS NULL))
);

ALTER TABLE public.servo_legacy_completion_policy ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.legacy_order_completion_approvals ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.servo_legacy_completion_policy,
  public.legacy_order_completion_approvals FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.legacy_order_completion_approvals TO authenticated;

CREATE POLICY legacy_order_completion_approvals_admin_select
ON public.legacy_order_completion_approvals
FOR SELECT TO authenticated
USING (private.is_active() AND private.is_admin());

CREATE OR REPLACE FUNCTION public.admin_list_legacy_completion_candidates()
RETURNS TABLE (
  id uuid,
  customer_id uuid,
  professional_id uuid,
  service_name text,
  category_name text,
  status text,
  price_offer numeric,
  currency_code char(3),
  created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_active() OR NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT o.id, o.customer_id, o.professional_id, o.service_name,
    o.category_name, o.status, o.price_offer, o.currency_code, o.created_at
  FROM public.orders AS o
  CROSS JOIN public.servo_legacy_completion_policy AS policy
  WHERE o.status = 'assigned'
    AND o.professional_id IS NOT NULL
    AND o.created_at < policy.rollout_cutoff
    AND NOT EXISTS (
      SELECT 1 FROM public.legacy_order_completion_approvals AS a
      WHERE a.order_id = o.id
    )
  ORDER BY o.created_at ASC;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_approve_legacy_order_completion(
  p_order_id uuid,
  p_customer_id uuid,
  p_professional_id uuid,
  p_reason text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_approval_id uuid;
BEGIN
  IF NOT private.is_active() OR NOT private.is_admin() THEN
    RAISE EXCEPTION 'Active admin required' USING ERRCODE = '42501';
  END IF;
  IF p_reason IS NULL OR length(btrim(p_reason)) NOT BETWEEN 20 AND 2000 THEN
    RAISE EXCEPTION 'Provide at least 20 characters of review evidence' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id
  FOR UPDATE;

  IF NOT FOUND
    OR v_order.status <> 'assigned'
    OR v_order.customer_id IS DISTINCT FROM p_customer_id
    OR v_order.professional_id IS DISTINCT FROM p_professional_id
    OR NOT EXISTS (
      SELECT 1 FROM public.servo_legacy_completion_policy AS policy
      WHERE v_order.created_at < policy.rollout_cutoff
    ) THEN
    RAISE EXCEPTION 'This order is not eligible for legacy completion approval' USING ERRCODE = '55000';
  END IF;

  INSERT INTO public.legacy_order_completion_approvals
    (order_id, customer_id, professional_id, approved_by, approval_reason)
  VALUES
    (v_order.id, v_order.customer_id, v_order.professional_id, auth.uid(), btrim(p_reason))
  RETURNING order_id INTO v_approval_id;

  PERFORM private.write_admin_audit(
    'other_admin_action', 'legacy_order_completion_approvals', v_order.id,
    NULL,
    jsonb_build_object(
      'customer_id', v_order.customer_id,
      'professional_id', v_order.professional_id
    ),
    jsonb_build_object('reason', btrim(p_reason))
  );

  RETURN v_approval_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.customer_has_legacy_completion_approval(
  p_order_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;

  RETURN EXISTS (
    SELECT 1
    FROM public.orders AS o
    JOIN public.legacy_order_completion_approvals AS a
      ON a.order_id = o.id
     AND a.customer_id = o.customer_id
     AND a.professional_id = o.professional_id
    JOIN public.servo_legacy_completion_policy AS policy
      ON o.created_at < policy.rollout_cutoff
    WHERE o.id = p_order_id
      AND o.customer_id = auth.uid()
      AND o.status = 'assigned'
      AND o.professional_id IS NOT NULL
      AND a.consumed_at IS NULL
  );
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
  v_approval_order_id uuid;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id
  FOR UPDATE;

  IF NOT FOUND OR v_order.customer_id <> auth.uid()
    OR v_order.status <> 'assigned' OR v_order.professional_id IS NULL THEN
    RAISE EXCEPTION 'Assigned order not found' USING ERRCODE = '55000';
  END IF;

  -- Admin-approved legacy completion consumes its one-time grant and does not
  -- create a warranty because its service date/term cannot be safely inferred.
  UPDATE public.legacy_order_completion_approvals AS a
  SET consumed_at = v_completed_at,
      consumed_by = auth.uid()
  WHERE a.order_id = v_order.id
    AND a.customer_id = v_order.customer_id
    AND a.professional_id = v_order.professional_id
    AND a.consumed_at IS NULL
    AND v_order.created_at < (
      SELECT policy.rollout_cutoff
      FROM public.servo_legacy_completion_policy AS policy
      WHERE policy.singleton
    )
  RETURNING a.order_id INTO v_approval_order_id;

  IF v_approval_order_id IS NOT NULL THEN
    UPDATE public.orders
    SET status = 'completed'
    WHERE id = p_order_id
      AND customer_id = auth.uid()
      AND professional_id = v_order.professional_id
      AND status = 'assigned';
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Assigned order changed during completion' USING ERRCODE = '55000';
    END IF;

    PERFORM private.record_order_activity(
      p_order_id,
      'order_completed',
      jsonb_build_object('legacy_admin_approved', true)
    );
    RETURN;
  END IF;

  -- All non-grandfathered orders retain the OTP and warranty requirements.
  IF v_order.service_started_at IS NULL
    OR v_order.warranty_duration_days IS NULL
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

  UPDATE public.orders
  SET status = 'completed'
  WHERE id = p_order_id
    AND customer_id = auth.uid()
    AND professional_id = v_order.professional_id
    AND status = 'assigned';
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Assigned order changed during completion' USING ERRCODE = '55000';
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

REVOKE ALL ON FUNCTION public.admin_list_legacy_completion_candidates() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.admin_approve_legacy_order_completion(uuid, uuid, uuid, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.customer_has_legacy_completion_approval(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.complete_order(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_list_legacy_completion_candidates(),
  public.admin_approve_legacy_order_completion(uuid, uuid, uuid, text),
  public.customer_has_legacy_completion_approval(uuid),
  public.complete_order(uuid) TO authenticated;

COMMIT;
