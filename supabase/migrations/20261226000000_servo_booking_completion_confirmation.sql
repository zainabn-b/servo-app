BEGIN;

-- Forward-only booking lifecycle: keep PIN verification as the service-start
-- gate, then require technician arrival + completion submission + customer OK.
DO $$
BEGIN
  IF to_regclass('public.technician_arrival_verifications') IS NULL
     OR to_regclass('public.service_warranties') IS NULL
     OR to_regclass('public.legacy_order_completion_approvals') IS NULL
     OR to_regclass('public.servo_legacy_completion_policy') IS NULL THEN
    RAISE EXCEPTION 'Apply and verify arrival, digital-warranty, and legacy-completion migrations first';
  END IF;
END;
$$;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS arrived_at timestamptz,
  ADD COLUMN IF NOT EXISTS work_completion_submitted_at timestamptz,
  ADD COLUMN IF NOT EXISTS customer_confirmed_at timestamptz,
  ADD COLUMN IF NOT EXISTS completion_issue_report_id uuid REFERENCES public.reports(id) ON DELETE SET NULL;

UPDATE public.orders SET
  work_completion_submitted_at=COALESCE(work_completion_submitted_at,updated_at,created_at),
  customer_confirmed_at=COALESCE(customer_confirmed_at,updated_at,created_at)
WHERE status='completed';

ALTER TABLE public.orders DROP CONSTRAINT IF EXISTS orders_status_check;
ALTER TABLE public.orders DROP CONSTRAINT IF EXISTS orders_professional_status_consistency_check;
ALTER TABLE public.orders ADD CONSTRAINT orders_status_check CHECK (
  status IN ('waiting','pending','assigned','awaiting_customer_confirmation','completed','cancelled')
);
ALTER TABLE public.orders ADD CONSTRAINT orders_professional_status_consistency_check CHECK (
  (status NOT IN ('assigned','awaiting_customer_confirmation','completed') OR professional_id IS NOT NULL)
  AND (status NOT IN ('waiting','pending') OR professional_id IS NULL)
  AND (status <> 'completed' OR customer_confirmed_at IS NOT NULL)
  AND (status <> 'awaiting_customer_confirmation' OR work_completion_submitted_at IS NOT NULL)
);

ALTER TABLE public.service_warranties
  ADD COLUMN IF NOT EXISTS warranty_number text,
  ADD COLUMN IF NOT EXISTS warranty_terms text NOT NULL DEFAULT 'Warranty covers the listed service work only. Damage from misuse, external causes, or unrelated faults is excluded.',
  ADD COLUMN IF NOT EXISTS work_completed_at timestamptz;
UPDATE public.service_warranties
SET warranty_number = 'SV-' || to_char(service_date AT TIME ZONE 'UTC','YYYYMMDD') || '-' || upper(substr(replace(id::text,'-',''),1,10)),
    work_completed_at = COALESCE(work_completed_at, service_date)
WHERE warranty_number IS NULL OR work_completed_at IS NULL;
ALTER TABLE public.service_warranties ALTER COLUMN warranty_number SET NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS service_warranties_number_unique ON public.service_warranties(warranty_number);

CREATE OR REPLACE VIEW public.service_warranties_with_status
WITH (security_invoker = true) AS
SELECT w.id,w.order_id,w.customer_id,w.professional_id,w.service_date,w.service_details,
  w.duration_days,w.expires_at,
  CASE WHEN w.status='claim_approved' THEN 'Claim approved'
    WHEN EXISTS (SELECT 1 FROM public.warranty_claims c WHERE c.warranty_id=w.id AND c.status='pending') THEN 'Claim pending'
    WHEN w.expires_at<=now() OR w.status='expired' THEN 'Expired' ELSE 'Active' END AS status,
  w.created_at,w.warranty_number,w.warranty_terms,w.work_completed_at
FROM public.service_warranties w;
GRANT SELECT ON public.service_warranties_with_status TO authenticated;


ALTER TABLE public.order_activity DROP CONSTRAINT IF EXISTS order_activity_event_type_check;
ALTER TABLE public.order_activity ADD CONSTRAINT order_activity_event_type_check CHECK (event_type IN (
  'order_created','professional_applied','application_accepted','order_assigned',
  'technician_arrived','work_completion_submitted','completion_issue_reported',
  'order_cancelled','order_restored','order_completed'
));

CREATE OR REPLACE FUNCTION public.technician_confirm_arrived(p_order_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_order public.orders%ROWTYPE;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE='42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id=p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.professional_id<>auth.uid() OR v_order.status<>'assigned' THEN
    RAISE EXCEPTION 'Assigned booking not found' USING ERRCODE='42501';
  END IF;
  IF v_order.service_started_at IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.technician_arrival_verifications v
    WHERE v.order_id=p_order_id AND v.customer_id=v_order.customer_id
      AND v.professional_id=auth.uid() AND v.verified_at IS NOT NULL
  ) THEN RAISE EXCEPTION 'Customer must verify the arrival PIN first' USING ERRCODE='55000'; END IF;
  IF v_order.arrived_at IS NOT NULL THEN RETURN; END IF;
  UPDATE public.orders SET arrived_at=clock_timestamp() WHERE id=p_order_id;
  PERFORM private.record_order_activity(p_order_id,'technician_arrived','{}'::jsonb);
  PERFORM private.insert_notification(v_order.customer_id,
    'Your technician has arrived and passed the arrival PIN check.',p_order_id,
    'Technician arrived','technician_arrived');
END; $$;

CREATE OR REPLACE FUNCTION public.professional_submit_work_completion(p_order_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_order public.orders%ROWTYPE;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE='42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id=p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.professional_id<>auth.uid() OR v_order.status<>'assigned' THEN
    RAISE EXCEPTION 'Assigned booking not found' USING ERRCODE='42501';
  END IF;
  IF v_order.arrived_at IS NULL OR v_order.service_started_at IS NULL THEN
    RAISE EXCEPTION 'Verify the arrival PIN and mark arrival before submitting completion' USING ERRCODE='55000';
  END IF;
  UPDATE public.orders SET status='awaiting_customer_confirmation',
    work_completion_submitted_at=clock_timestamp() WHERE id=p_order_id;
  PERFORM private.record_order_activity(p_order_id,'work_completion_submitted','{}'::jsonb);
  PERFORM private.insert_notification(v_order.customer_id,
    'The technician has completed your work. Please check the service and confirm Done, or report an issue.',
    p_order_id,'Work completed — confirmation needed','work_completion_submitted');
END; $$;

CREATE OR REPLACE FUNCTION public.professional_generate_warranty(
  p_order_id uuid, p_duration_days integer, p_terms text DEFAULT NULL
) RETURNS text LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_order public.orders%ROWTYPE; v_number text; v_now timestamptz:=clock_timestamp();
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('professional') THEN
    RAISE EXCEPTION 'Active professional required' USING ERRCODE='42501';
  END IF;
  IF p_duration_days NOT IN (7,15,30) THEN
    RAISE EXCEPTION 'Warranty duration must be 7, 15, or 30 days' USING ERRCODE='22023';
  END IF;
  IF p_terms IS NOT NULL AND length(btrim(p_terms)) NOT BETWEEN 10 AND 2000 THEN
    RAISE EXCEPTION 'Warranty terms must contain 10 to 2000 characters' USING ERRCODE='22023';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id=p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.professional_id<>auth.uid()
     OR v_order.status<>'awaiting_customer_confirmation'
     OR v_order.work_completion_submitted_at IS NULL THEN
    RAISE EXCEPTION 'Your submitted completed booking was not found' USING ERRCODE='42501';
  END IF;
  IF EXISTS (SELECT 1 FROM public.service_warranties WHERE order_id=p_order_id) THEN
    RAISE EXCEPTION 'A warranty already exists for this booking' USING ERRCODE='55000';
  END IF;
  v_number:='SV-'||to_char(v_now AT TIME ZONE 'UTC','YYYYMMDD')||'-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10));
  INSERT INTO public.service_warranties(order_id,customer_id,professional_id,service_date,
    service_details,duration_days,expires_at,status,warranty_number,warranty_terms,work_completed_at)
  VALUES(p_order_id,v_order.customer_id,auth.uid(),v_order.work_completion_submitted_at,
    concat_ws(' — ',v_order.category_name,v_order.service_name,nullif(btrim(v_order.description),'')),
    p_duration_days,v_order.work_completion_submitted_at+make_interval(days=>p_duration_days),
    'active',v_number,COALESCE(NULLIF(btrim(p_terms),''),'Warranty covers the listed service work only. Damage from misuse, external causes, or unrelated faults is excluded.'),
    v_order.work_completion_submitted_at);
  UPDATE public.orders SET warranty_duration_days=p_duration_days WHERE id=p_order_id;
  PERFORM private.record_order_activity(p_order_id,'order_completed',jsonb_build_object('warranty_created',true,'warranty_number',v_number));
  PERFORM private.insert_notification(v_order.customer_id,
    'Your technician issued warranty '||v_number||' for '||p_duration_days::text||' days.',p_order_id,
    'Digital warranty issued','warranty_created');
  RETURN v_number;
END; $$;

CREATE OR REPLACE FUNCTION public.customer_report_completion_issue(p_order_id uuid,p_details text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_order public.orders%ROWTYPE; v_report uuid;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE='42501';
  END IF;
  IF p_details IS NULL OR length(btrim(p_details)) NOT BETWEEN 5 AND 2000 THEN
    RAISE EXCEPTION 'Describe the issue in 5 to 2000 characters' USING ERRCODE='22023';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id=p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.customer_id<>auth.uid() OR v_order.status<>'awaiting_customer_confirmation' THEN
    RAISE EXCEPTION 'Booking awaiting your confirmation not found' USING ERRCODE='42501';
  END IF;
  INSERT INTO public.reports(reporter_id,reported_profile_id,reported_order_id,reason,details,status)
  VALUES(auth.uid(),v_order.professional_id,p_order_id,'Issue with completed service',btrim(p_details),'pending')
  RETURNING id INTO v_report;
  UPDATE public.orders SET completion_issue_report_id=v_report WHERE id=p_order_id;
  PERFORM private.record_order_activity(p_order_id,'completion_issue_reported',jsonb_build_object('report_id',v_report));
  PERFORM private.insert_notification(v_order.professional_id,
    'The customer reported an issue and has not confirmed completion.',p_order_id,
    'Customer reported a service issue','completion_issue_reported');
  RETURN v_report;
END; $$;

CREATE OR REPLACE FUNCTION public.customer_confirm_work_completion(p_order_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_order public.orders%ROWTYPE;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE='42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id=p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.customer_id<>auth.uid() OR v_order.status<>'awaiting_customer_confirmation'
     OR v_order.work_completion_submitted_at IS NULL THEN
    RAISE EXCEPTION 'Booking awaiting your confirmation not found' USING ERRCODE='42501';
  END IF;
  UPDATE public.orders SET status='completed',customer_confirmed_at=clock_timestamp()
  WHERE id=p_order_id;
  PERFORM private.record_order_activity(p_order_id,'order_completed','{}'::jsonb);
  PERFORM private.insert_notification(v_order.professional_id,
    'The customer confirmed your work as completed.',p_order_id,'Work confirmed','order_completed');
END; $$;

-- Preserve the existing one-time Admin-approved legacy completion path, while
-- removing the old shortcut that let a customer complete a current assigned job.
CREATE OR REPLACE FUNCTION public.complete_order(p_order_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_order public.orders%ROWTYPE; v_now timestamptz:=clock_timestamp(); v_approved uuid;
BEGIN
  IF NOT private.is_active() OR NOT private.has_role('customer') THEN
    RAISE EXCEPTION 'Active customer required' USING ERRCODE='42501';
  END IF;
  SELECT * INTO v_order FROM public.orders WHERE id=p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.customer_id<>auth.uid() OR v_order.professional_id IS NULL THEN
    RAISE EXCEPTION 'Booking not found' USING ERRCODE='42501';
  END IF;
  IF v_order.status='awaiting_customer_confirmation' THEN
    PERFORM public.customer_confirm_work_completion(p_order_id);
    RETURN;
  END IF;
  UPDATE public.legacy_order_completion_approvals a SET consumed_at=v_now,consumed_by=auth.uid()
  WHERE a.order_id=p_order_id AND a.customer_id=auth.uid()
    AND a.professional_id=v_order.professional_id AND a.consumed_at IS NULL
    AND v_order.status='assigned'
    AND v_order.created_at < (SELECT p.rollout_cutoff FROM public.servo_legacy_completion_policy p WHERE p.singleton)
  RETURNING a.order_id INTO v_approved;
  IF v_approved IS NULL THEN
    RAISE EXCEPTION 'Technician must submit work for your confirmation first' USING ERRCODE='55000';
  END IF;
  UPDATE public.orders SET status='completed',customer_confirmed_at=v_now WHERE id=p_order_id;
  PERFORM private.record_order_activity(p_order_id,'order_completed',jsonb_build_object('legacy_admin_approved',true));
END; $$;

REVOKE ALL ON FUNCTION public.technician_confirm_arrived(uuid),
  public.professional_submit_work_completion(uuid),
  public.professional_generate_warranty(uuid,integer,text),
  public.customer_report_completion_issue(uuid,text),
  public.customer_confirm_work_completion(uuid),
  public.complete_order(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.technician_confirm_arrived(uuid),
  public.professional_submit_work_completion(uuid),
  public.professional_generate_warranty(uuid,integer,text),
  public.customer_report_completion_issue(uuid,text),
  public.customer_confirm_work_completion(uuid),
  public.complete_order(uuid) TO authenticated;

COMMIT;
