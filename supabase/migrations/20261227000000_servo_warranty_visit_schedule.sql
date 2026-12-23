BEGIN;

ALTER TABLE public.warranty_claims
  ADD COLUMN IF NOT EXISTS professional_visit_date date,
  ADD COLUMN IF NOT EXISTS professional_response text,
  ADD COLUMN IF NOT EXISTS professional_responded_at timestamptz;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.warranty_claims'::regclass
      AND conname = 'warranty_claim_professional_response_check'
  ) THEN
    ALTER TABLE public.warranty_claims
      ADD CONSTRAINT warranty_claim_professional_response_check CHECK (
        (professional_visit_date IS NULL AND professional_response IS NULL
          AND professional_responded_at IS NULL)
        OR (professional_visit_date IS NOT NULL
          AND professional_response IS NOT NULL
          AND professional_responded_at IS NOT NULL
          AND length(btrim(professional_response)) BETWEEN 5 AND 500)
      );
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.professional_schedule_warranty_visit(
  p_claim_id uuid,
  p_visit_date date,
  p_response text
) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_claim public.warranty_claims%ROWTYPE;
  v_order_id uuid;
  v_message text;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE = '42501';
  END IF;
  IF p_visit_date IS NULL OR p_visit_date < current_date THEN
    RAISE EXCEPTION 'Visit date must be today or a future date' USING ERRCODE = '22023';
  END IF;
  IF p_response IS NULL OR length(btrim(p_response)) NOT BETWEEN 5 AND 500 THEN
    RAISE EXCEPTION 'Write a message of 5 to 500 characters for the customer' USING ERRCODE = '22023';
  END IF;

  SELECT c.*
  INTO v_claim
  FROM public.warranty_claims c
  JOIN public.service_warranties w ON w.id = c.warranty_id
  WHERE c.id = p_claim_id AND w.professional_id = auth.uid()
  FOR UPDATE OF c;
  IF NOT FOUND OR v_claim.status NOT IN ('pending', 'approved') THEN
    RAISE EXCEPTION 'Open warranty claim for your service was not found' USING ERRCODE = '55000';
  END IF;
  SELECT order_id INTO v_order_id
  FROM public.service_warranties WHERE id = v_claim.warranty_id;

  v_message := btrim(p_response);
  UPDATE public.warranty_claims
  SET professional_visit_date = p_visit_date,
      professional_response = v_message,
      professional_responded_at = clock_timestamp()
  WHERE id = p_claim_id;

  PERFORM private.insert_notification(
    v_claim.customer_id,
    'Your technician plans to visit on ' || to_char(p_visit_date, 'YYYY-MM-DD') || ': ' || v_message,
    v_order_id,
    'Technician visit scheduled',
    'warranty_visit_scheduled'
  );
END;
$$;

REVOKE ALL ON FUNCTION public.professional_schedule_warranty_visit(uuid, date, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.professional_schedule_warranty_visit(uuid, date, text)
  TO authenticated;

COMMIT;
