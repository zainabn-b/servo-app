BEGIN;

-- Separate, bounded sequences keep customer and professional numbers independent.
CREATE SEQUENCE IF NOT EXISTS public.customer_account_number_seq
  AS bigint MINVALUE 1 MAXVALUE 9999 START WITH 1 NO CYCLE;
CREATE SEQUENCE IF NOT EXISTS public.professional_account_number_seq
  AS bigint MINVALUE 1001 MAXVALUE 9999 START WITH 1001 NO CYCLE;

REVOKE ALL ON SEQUENCE public.customer_account_number_seq FROM PUBLIC, anon;
REVOKE ALL ON SEQUENCE public.professional_account_number_seq FROM PUBLIC, anon;

ALTER TABLE public.customers
  ADD COLUMN IF NOT EXISTS customer_number bigint;
ALTER TABLE public.professionals
  ADD COLUMN IF NOT EXISTS professional_number bigint;

-- Existing rows have never had these IDs. Assign their initial IDs deterministically
-- without changing profile UUIDs or any related order/history records.
WITH numbered AS (
  SELECT profile_id, row_number() OVER (ORDER BY created_at, profile_id) AS account_number
  FROM public.customers
  WHERE customer_number IS NULL
)
UPDATE public.customers AS customer
SET customer_number = numbered.account_number
FROM numbered
WHERE customer.profile_id = numbered.profile_id;

WITH numbered AS (
  SELECT profile_id,
         1000 + row_number() OVER (ORDER BY created_at, profile_id) AS account_number
  FROM public.professionals
  WHERE professional_number IS NULL
)
UPDATE public.professionals AS professional
SET professional_number = numbered.account_number
FROM numbered
WHERE professional.profile_id = numbered.profile_id;

-- Flush existing profile audit trigger events before changing table constraints.
COMMIT;

BEGIN;

DO $validate_capacity$
BEGIN
  IF (SELECT count(*) FROM public.customers) > 9999 THEN
    RAISE EXCEPTION 'Customer ID capacity exceeded (maximum 9999)';
  END IF;
  IF (SELECT count(*) FROM public.professionals) > 8999 THEN
    RAISE EXCEPTION 'Technician ID capacity exceeded (1001 through 9999)';
  END IF;
END;
$validate_capacity$;

ALTER TABLE public.customers
  ALTER COLUMN customer_number SET NOT NULL,
  ALTER COLUMN customer_number SET DEFAULT nextval('public.customer_account_number_seq');
ALTER TABLE public.professionals
  ALTER COLUMN professional_number SET NOT NULL,
  ALTER COLUMN professional_number SET DEFAULT nextval('public.professional_account_number_seq');

DO $add_unique_constraints$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint WHERE conrelid='public.customers'::regclass AND conname='customers_customer_number_unique') THEN
    ALTER TABLE public.customers ADD CONSTRAINT customers_customer_number_unique UNIQUE (customer_number);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint WHERE conrelid='public.customers'::regclass AND conname='customers_customer_number_range') THEN
    ALTER TABLE public.customers ADD CONSTRAINT customers_customer_number_range CHECK (customer_number BETWEEN 1 AND 9999);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint WHERE conrelid='public.professionals'::regclass AND conname='professionals_professional_number_unique') THEN
    ALTER TABLE public.professionals ADD CONSTRAINT professionals_professional_number_unique UNIQUE (professional_number);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint WHERE conrelid='public.professionals'::regclass AND conname='professionals_professional_number_range') THEN
    ALTER TABLE public.professionals ADD CONSTRAINT professionals_professional_number_range CHECK (professional_number BETWEEN 1001 AND 9999);
  END IF;
END;
$add_unique_constraints$;

-- Resume each sequence after the highest preserved/assigned value. Empty tables
-- keep the first values at 0001 and 1001 respectively.
SELECT setval('public.customer_account_number_seq',
  COALESCE((SELECT max(customer_number) FROM public.customers), 1),
  EXISTS (SELECT 1 FROM public.customers));
SELECT setval('public.professional_account_number_seq',
  COALESCE((SELECT max(professional_number) FROM public.professionals), 1001),
  EXISTS (SELECT 1 FROM public.professionals));

CREATE OR REPLACE FUNCTION private.prevent_account_number_change()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF TG_TABLE_NAME = 'customers' AND NEW.customer_number IS DISTINCT FROM OLD.customer_number THEN
    RAISE EXCEPTION 'Customer ID cannot be changed' USING ERRCODE = '42501';
  ELSIF TG_TABLE_NAME = 'professionals' AND NEW.professional_number IS DISTINCT FROM OLD.professional_number THEN
    RAISE EXCEPTION 'Technician ID cannot be changed' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS customers_account_number_immutable ON public.customers;
CREATE TRIGGER customers_account_number_immutable
BEFORE UPDATE OF customer_number ON public.customers
FOR EACH ROW EXECUTE FUNCTION private.prevent_account_number_change();

DROP TRIGGER IF EXISTS professionals_account_number_immutable ON public.professionals;
CREATE TRIGGER professionals_account_number_immutable
BEFORE UPDATE OF professional_number ON public.professionals
FOR EACH ROW EXECUTE FUNCTION private.prevent_account_number_change();

REVOKE UPDATE (customer_number) ON public.customers FROM authenticated;
REVOKE UPDATE (professional_number) ON public.professionals FROM authenticated;
GRANT SELECT (customer_number) ON public.customers TO authenticated;
GRANT SELECT (professional_number) ON public.professionals TO authenticated;

COMMIT;
