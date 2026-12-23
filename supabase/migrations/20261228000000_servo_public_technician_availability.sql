BEGIN;

-- Keep approved technicians visible when offline so customers can see their
-- actual status. Availability remains a separate booking decision.
CREATE OR REPLACE FUNCTION private.is_approved_professional(p_profile_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.professionals AS pr
    JOIN public.profiles AS p ON p.id = pr.profile_id
    JOIN public.account_controls AS ac ON ac.profile_id = p.id
    WHERE pr.profile_id = p_profile_id
      AND p.role = 'professional'
      AND NOT ac.is_disabled
      AND pr.approval_status = 'approved'
  )
$$;

CREATE OR REPLACE FUNCTION public.create_direct_order(
  p_service_id uuid,
  p_price_offer numeric,
  p_description text,
  p_service_date date,
  p_service_time text,
  p_location jsonb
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

  SELECT * INTO v_service
  FROM public.services
  WHERE id = p_service_id AND is_active;

  IF NOT FOUND OR NOT private.is_active_profile(v_service.professional_id) THEN
    RAISE EXCEPTION 'Active service not found' USING ERRCODE = 'P0002';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.professionals AS pr
    WHERE pr.profile_id = v_service.professional_id
      AND pr.approval_status = 'approved'
      AND pr.availability_status = 'available'
  ) THEN
    RAISE EXCEPTION 'This technician is currently offline and not taking bookings' USING ERRCODE = '55000';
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

COMMIT;
