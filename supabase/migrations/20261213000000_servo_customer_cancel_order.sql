BEGIN;

DO $preflight$
BEGIN
  IF to_regclass('public.orders') IS NULL
    OR to_regclass('public.order_applications') IS NULL THEN
    RAISE EXCEPTION 'Required ServO order tables are missing';
  END IF;

  IF to_regprocedure('private.is_active()') IS NULL
    OR to_regprocedure('private.has_role(text)') IS NULL
    OR to_regprocedure('private.record_order_activity(uuid,text,jsonb)') IS NULL
    OR to_regprocedure('private.insert_notification(uuid,text,uuid,text,text)') IS NULL THEN
    RAISE EXCEPTION 'Required ServO authorization or notification functions are missing';
  END IF;
END;
$preflight$;

CREATE OR REPLACE FUNCTION public.customer_cancel_order(p_order_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order public.orders%ROWTYPE;
  v_professional_ids uuid[];
  v_professional_id uuid;
  v_closed_application_count integer;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id
  FOR UPDATE;

  IF NOT FOUND
    OR v_order.customer_id <> auth.uid()
    OR v_order.status NOT IN ('waiting', 'pending', 'assigned') THEN
    RAISE EXCEPTION 'Cancellable booking not found' USING ERRCODE = '55000';
  END IF;

  SELECT COALESCE(array_agg(DISTINCT professional_id), ARRAY[]::uuid[])
  INTO v_professional_ids
  FROM public.order_applications
  WHERE order_id = p_order_id
    AND status IN ('pending', 'accepted');

  IF v_order.professional_id IS NOT NULL
    AND NOT (v_order.professional_id = ANY(v_professional_ids)) THEN
    v_professional_ids := array_append(v_professional_ids, v_order.professional_id);
  END IF;

  UPDATE public.orders
  SET status = 'cancelled'
  WHERE id = p_order_id;

  UPDATE public.order_applications
  SET status = 'cancelled'
  WHERE order_id = p_order_id
    AND status IN ('pending', 'accepted');
  GET DIAGNOSTICS v_closed_application_count = ROW_COUNT;

  PERFORM private.record_order_activity(
    p_order_id,
    'order_cancelled',
    jsonb_build_object(
      'reason', 'customer_cancelled',
      'applications_closed', v_closed_application_count
    )
  );

  FOREACH v_professional_id IN ARRAY v_professional_ids LOOP
    PERFORM private.insert_notification(
      v_professional_id,
      'The customer cancelled the booking for ' || v_order.service_name,
      p_order_id,
      'Booking cancelled',
      'order_cancelled'
    );
  END LOOP;
END;
$$;

REVOKE ALL ON FUNCTION public.customer_cancel_order(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_cancel_order(uuid) TO authenticated;

COMMIT;
