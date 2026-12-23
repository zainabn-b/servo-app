-- Run after the onboarding migration and scripts/seed_demo_technicians.ps1.
-- Publishes one real, bookable PKR hourly service for each marked test account.
BEGIN;

CREATE TEMP TABLE _servo_customer_panel_expected ON COMMIT DROP AS
WITH input_data(technician_number, category_name, service_name, description) AS (
  VALUES
    (1006,'AC Technician','AC inspection and repair','Test account service. Inspection and common AC troubleshooting; parts quoted separately.'),
    (1007,'Electrician','Household electrical repair','Test account service. Diagnosis and minor household electrical repair.'),
    (1008,'Plumber','Home plumbing repair','Test account service. Common tap, pipe and drainage repair.'),
    (1009,'Carpenter','Door and furniture repair','Test account service. Common wooden door, cabinet and furniture repair.'),
    (1010,'Painter','Interior painting service','Test account service. Interior wall preparation and painting.'),
    (1011,'AC Technician','AC inspection and repair','Test account service. Inspection and common AC troubleshooting; parts quoted separately.'),
    (1012,'Plumber','Home plumbing repair','Test account service. Common tap, pipe and drainage repair.'),
    (1013,'Electrician','Household electrical repair','Test account service. Diagnosis and minor household electrical repair.'),
    (1014,'Appliance Repair','Home appliance repair','Test account service. Diagnosis and repair of common household appliances.'),
    (1015,'Carpenter','Door and furniture repair','Test account service. Common wooden door, cabinet and furniture repair.'),
    (1016,'Electrician','Household electrical repair','Test account service. Diagnosis and minor household electrical repair.'),
    (1017,'AC Technician','AC inspection and repair','Test account service. Inspection and common AC troubleshooting; parts quoted separately.'),
    (1018,'Plumber','Home plumbing repair','Test account service. Common tap, pipe and drainage repair.'),
    (1019,'Painter','Interior painting service','Test account service. Interior wall preparation and painting.'),
    (1020,'Appliance Repair','Home appliance repair','Test account service. Diagnosis and repair of common household appliances.'),
    (1021,'Carpenter','Door and furniture repair','Test account service. Common wooden door, cabinet and furniture repair.'),
    (1022,'Electrician','Household electrical repair','Test account service. Diagnosis and minor household electrical repair.'),
    (1023,'AC Technician','AC inspection and repair','Test account service. Inspection and common AC troubleshooting; parts quoted separately.'),
    (1024,'Plumber','Home plumbing repair','Test account service. Common tap, pipe and drainage repair.'),
    (1025,'Painter','Interior painting service','Test account service. Interior wall preparation and painting.')
), resolved AS (
  SELECT d.technician_number,d.category_name,d.service_name,d.description,
    p.id AS professional_id,c.id AS category_id
  FROM input_data d
  JOIN public.professionals pr ON pr.professional_number=d.technician_number
  JOIN public.profiles p ON p.id=pr.profile_id AND p.role='professional' AND p.is_test_account
  JOIN auth.users u ON u.id=p.id AND u.email='technician'||d.technician_number||'@example.com'
    AND u.email_confirmed_at IS NOT NULL AND u.app_metadata ->> 'servo_demo_seed'='servo-final-project-v1'
  JOIN public.service_categories c ON c.name=d.category_name
)
SELECT * FROM resolved;

DO $verify_accounts$
BEGIN
  IF (SELECT count(*) FROM _servo_customer_panel_expected) <> 20 THEN
    RAISE EXCEPTION 'Expected 20 confirmed, marked test technicians with IDs 1006–1025; found %',
      (SELECT count(*) FROM _servo_customer_panel_expected);
  END IF;
END;
$verify_accounts$;

DO $conflict_check$
BEGIN
  IF EXISTS (
    SELECT 1 FROM _servo_customer_panel_expected e
    JOIN public.services s ON s.professional_id=e.professional_id AND s.service_name=e.service_name
    WHERE s.category_id IS DISTINCT FROM e.category_id OR s.category_name IS DISTINCT FROM e.category_name
       OR s.price IS DISTINCT FROM 1500 OR s.currency_code IS DISTINCT FROM 'PKR'
       OR s.unit IS DISTINCT FROM 'per hour' OR s.is_active IS DISTINCT FROM TRUE
  ) THEN RAISE EXCEPTION 'Existing test service conflicts with the requested catalog; no service changed'; END IF;
END;
$conflict_check$;

INSERT INTO public.services(professional_id,category_id,category_name,service_name,description,price,currency_code,unit,is_active)
SELECT e.professional_id,e.category_id,e.category_name,e.service_name,e.description,1500,'PKR','per hour',true
FROM _servo_customer_panel_expected e
WHERE NOT EXISTS (
  SELECT 1 FROM public.services s WHERE s.professional_id=e.professional_id AND s.service_name=e.service_name
);

SELECT count(*) AS verified_bookable_test_services
FROM public.services s JOIN _servo_customer_panel_expected e
  ON e.professional_id=s.professional_id AND e.service_name=s.service_name
WHERE s.is_active AND s.price=1500 AND s.currency_code='PKR' AND s.unit='per hour';
COMMIT;
