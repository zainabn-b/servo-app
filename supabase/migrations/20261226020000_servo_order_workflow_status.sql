BEGIN;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS workflow_status text NOT NULL DEFAULT 'pending';

UPDATE public.orders SET workflow_status = CASE
  WHEN status IN ('waiting','pending','cancelled','completed','awaiting_customer_confirmation') THEN status
  WHEN work_completion_submitted_at IS NOT NULL THEN 'awaiting_customer_confirmation'
  WHEN arrived_at IS NOT NULL THEN 'arrived'
  WHEN service_started_at IS NOT NULL THEN 'arrival_pin_verified'
  ELSE 'assigned'
END;

ALTER TABLE public.orders DROP CONSTRAINT IF EXISTS orders_workflow_status_check;
ALTER TABLE public.orders ADD CONSTRAINT orders_workflow_status_check CHECK (
  workflow_status IN ('waiting','pending','assigned','arrival_pin_verified','arrived',
    'awaiting_customer_confirmation','completed','cancelled')
);

CREATE OR REPLACE FUNCTION private.sync_order_workflow_status()
RETURNS trigger LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  NEW.workflow_status := CASE
    WHEN NEW.status IN ('waiting','pending','cancelled','completed','awaiting_customer_confirmation') THEN NEW.status
    WHEN NEW.work_completion_submitted_at IS NOT NULL THEN 'awaiting_customer_confirmation'
    WHEN NEW.arrived_at IS NOT NULL THEN 'arrived'
    WHEN NEW.service_started_at IS NOT NULL THEN 'arrival_pin_verified'
    ELSE 'assigned'
  END;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS orders_sync_workflow_status ON public.orders;
CREATE TRIGGER orders_sync_workflow_status
BEFORE INSERT OR UPDATE OF status,service_started_at,arrived_at,work_completion_submitted_at,customer_confirmed_at
ON public.orders FOR EACH ROW EXECUTE FUNCTION private.sync_order_workflow_status();

COMMIT;
