-- ServO demo service seed. Manual SQL Editor execution only.
-- Create Auth users first with scripts/seed_demo_technicians.ps1.
-- Inserts service rows only; never creates Auth users, updates/deletes listings, or deletes data.
BEGIN;

-- Serialize reruns so concurrent manual executions cannot race the NOT EXISTS check.
SELECT pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('servo.demo.services.seed.v1'));
-- Also block unrelated concurrent service inserts while validating and seeding.
LOCK TABLE public.services IN SHARE ROW EXCLUSIVE MODE;

DO $seed_preflight$
DECLARE
  v_expected text[] := ARRAY[
    'Cleaning',
    'Plumbing',
    'Electrical',
    'Carpentry',
    'Painting',
    'House Cleaning',
    'Carpet Cleaning',
    'Window Cleaning',
    'Leak Repair',
    'Drain Cleaning',
    'Pipe Installation',
    'Wiring',
    'Light Installation',
    'Fan Repair',
    'Furniture Making',
    'Door Repair',
    'Custom Shelves',
    'Interior Painting',
    'Exterior Painting',
    'Wallpaper Installation'
  ];
  v_account_count integer;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='profiles'
      AND column_name='city' AND data_type='text')
    OR NOT EXISTS (SELECT 1 FROM information_schema.columns
    WHERE table_schema='public' AND table_name='services'
      AND column_name='description' AND data_type='text') THEN
    RAISE EXCEPTION 'City-support migration must be applied before demo seeding';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conrelid='public.services'::regclass AND contype='c'
      AND pg_catalog.pg_get_constraintdef(oid) ILIKE '%currency_code%'
      AND pg_catalog.pg_get_constraintdef(oid) ILIKE '%PKR%') THEN
    RAISE EXCEPTION 'A PKR-compatible services currency constraint was not found';
  END IF;

  IF NOT has_column_privilege('authenticated','public.profiles','city','SELECT')
    OR NOT has_table_privilege('authenticated','public.services','SELECT')
    OR NOT has_table_privilege('authenticated','public.service_categories','SELECT')
    OR NOT has_table_privilege('authenticated','public.professionals','SELECT')
    OR EXISTS (
      SELECT 1
      FROM pg_catalog.pg_class AS c
      JOIN pg_catalog.pg_namespace AS n ON n.oid=c.relnamespace
      WHERE n.nspname='public'
        AND c.relname IN ('profiles','professionals','service_categories','services')
        AND NOT c.relrowsecurity
    )
    OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_policies
      WHERE schemaname='public' AND tablename='profiles'
        AND policyname='profiles_select_active_public_or_self' AND cmd='SELECT'
        AND roles @> ARRAY['authenticated']::name[]
        AND qual ILIKE '%private.is_active()%'
        AND qual ILIKE '%private.is_active_profile%')
    OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_policies
      WHERE schemaname='public' AND tablename='professionals'
        AND policyname='professionals_select_active' AND cmd='SELECT'
        AND roles @> ARRAY['authenticated']::name[]
        AND qual ILIKE '%private.is_active()%'
        AND qual ILIKE '%private.is_active_profile%')
    OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_policies
      WHERE schemaname='public' AND tablename='service_categories'
        AND policyname='categories_select_authenticated' AND cmd='SELECT'
        AND roles @> ARRAY['authenticated']::name[]
        AND qual ILIKE '%private.is_active()%')
    OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_policies
      WHERE schemaname='public' AND tablename='services'
        AND policyname='services_select_active' AND cmd='SELECT'
        AND permissive='PERMISSIVE'
        AND roles @> ARRAY['authenticated']::name[]
        AND qual ILIKE '%private.is_active()%'
        AND qual ILIKE '%is_active%'
        AND qual ILIKE '%is_active_profile%')
    OR NOT EXISTS (SELECT 1 FROM pg_catalog.pg_policies
      WHERE schemaname='public' AND tablename='services'
        AND policyname='services_select_role_scope'
        AND permissive='RESTRICTIVE' AND cmd='SELECT'
        AND roles @> ARRAY['authenticated']::name[]
        AND qual ILIKE '%has_role%customer%'
        AND qual ILIKE '%is_active%'
        AND qual ILIKE '%is_active_profile%') THEN
    RAISE EXCEPTION 'Expected customer-visible profile/service RLS and city grants are missing';
  END IF;

  IF (SELECT count(*) FROM public.service_categories) <> cardinality(v_expected)
    OR EXISTS (SELECT 1 FROM unnest(v_expected) AS expected(name)
      WHERE NOT EXISTS (SELECT 1 FROM public.service_categories AS c WHERE c.name=expected.name))
    OR EXISTS (SELECT 1 FROM public.service_categories AS c WHERE NOT (c.name=ANY(v_expected))) THEN
    RAISE EXCEPTION 'Hosted categories differ from the reviewed 20-category seed catalog';
  END IF;

  SELECT count(*) INTO v_account_count
  FROM auth.users AS u
  JOIN public.profiles AS p ON p.id=u.id
  JOIN public.professionals AS pr ON pr.profile_id=p.id
  JOIN public.account_controls AS ac ON ac.profile_id=p.id
  WHERE u.email ~ '^servo-demo-tech-(0[1-9]|[12][0-9]|30)@example[.]com$'
    AND u.raw_app_meta_data ->> 'servo_demo_seed'='servo-final-project-v1'
    AND p.role='professional'
    AND p.city IN ('Lahore','Karachi','Islamabad','Rawalpindi','Faisalabad','Sahiwal')
    AND NOT ac.is_disabled;

  IF v_account_count <> 30 THEN
    RAISE EXCEPTION 'Expected 30 active, correctly provisioned demo professionals; found %', v_account_count;
  END IF;

  IF EXISTS (
    SELECT p.city
    FROM auth.users AS u
    JOIN public.profiles AS p ON p.id=u.id
    WHERE u.email ~ '^servo-demo-tech-(0[1-9]|[12][0-9]|30)@example[.]com$'
      AND u.raw_app_meta_data ->> 'servo_demo_seed'='servo-final-project-v1'
    GROUP BY p.city
    HAVING count(*) <> 5
  ) OR (
    SELECT count(DISTINCT p.city)
    FROM auth.users AS u
    JOIN public.profiles AS p ON p.id=u.id
    WHERE u.email ~ '^servo-demo-tech-(0[1-9]|[12][0-9]|30)@example[.]com$'
      AND u.raw_app_meta_data ->> 'servo_demo_seed'='servo-final-project-v1'
  ) <> 6 THEN
    RAISE EXCEPTION 'Demo accounts must be distributed five each across the six catalog cities';
  END IF;
END;
$seed_preflight$;

CREATE TEMP TABLE _servo_demo_expected_services ON COMMIT DROP AS
WITH expected_categories(category_name, category_order) AS (
  VALUES
      ('Cleaning', 1),
      ('Plumbing', 2),
      ('Electrical', 3),
      ('Carpentry', 4),
      ('Painting', 5),
      ('House Cleaning', 6),
      ('Carpet Cleaning', 7),
      ('Window Cleaning', 8),
      ('Leak Repair', 9),
      ('Drain Cleaning', 10),
      ('Pipe Installation', 11),
      ('Wiring', 12),
      ('Light Installation', 13),
      ('Fan Repair', 14),
      ('Furniture Making', 15),
      ('Door Repair', 16),
      ('Custom Shelves', 17),
      ('Interior Painting', 18),
      ('Exterior Painting', 19),
      ('Wallpaper Installation', 20)
),
demo_accounts AS (
  SELECT u.id AS professional_id,
    row_number() OVER (ORDER BY u.email)::integer-1 AS account_index
  FROM auth.users AS u
  JOIN public.profiles AS p ON p.id=u.id
  JOIN public.professionals AS pr ON pr.profile_id=u.id
  JOIN public.account_controls AS ac ON ac.profile_id=u.id
  WHERE u.email ~ '^servo-demo-tech-(0[1-9]|[12][0-9]|30)@example[.]com$'
    AND u.raw_app_meta_data ->> 'servo_demo_seed'='servo-final-project-v1'
    AND p.role='professional' AND NOT ac.is_disabled
),
listing_data(category_name, category_order, service_name, description, price, unit, listing_index) AS (
  VALUES
      ('Cleaning', 1, 'Complete Home Deep Clean', 'Detailed room-by-room cleaning for apartments and family homes in Pakistan.', 4500.00, 'per home', 0),
      ('Cleaning', 1, 'Kitchen Degreasing and Sanitizing', 'Kitchen surfaces, cabinets and stovetop cleaned with suitable household products.', 1800.00, 'per kitchen', 1),
      ('Cleaning', 1, 'Bathroom Scrub and Descale', 'Tiles, fixtures and washroom surfaces scrubbed and rinsed.', 1400.00, 'per bathroom', 2),
      ('Cleaning', 1, 'Move-in Cleaning Service', 'Empty-home cleaning before a family moves into a new residence.', 5500.00, 'per home', 3),
      ('Cleaning', 1, 'Sofa and Upholstery Refresh', 'Fabric sofa vacuuming and spot treatment; material suitability checked first.', 2200.00, 'per set', 4),
      ('Cleaning', 1, 'Weekly Housekeeping Visit', 'Scheduled maintenance cleaning for a typical two-bedroom home.', 2500.00, 'per visit', 5),
      ('Plumbing', 2, 'Emergency Tap and Pipe Leak Repair', 'Inspection and repair of common kitchen or bathroom tap and pipe leaks.', 1800.00, 'per visit', 0),
      ('Plumbing', 2, 'Washroom Flush Tank Repair', 'Diagnosis and repair of flush tank valves and water flow.', 1600.00, 'per unit', 1),
      ('Plumbing', 2, 'Kitchen Sink Drain Clearing', 'Clearing a slow or blocked domestic sink drain using suitable tools.', 2000.00, 'per visit', 2),
      ('Plumbing', 2, 'Water Motor Connection Check', 'Inspection of household water motor connections and visible pipe joints.', 2500.00, 'per visit', 3),
      ('Plumbing', 2, 'New Basin Mixer Installation', 'Removal of an old mixer and fitting of a customer-supplied replacement.', 2200.00, 'per fixture', 4),
      ('Plumbing', 2, 'Overhead Tank Float Valve Service', 'Float valve adjustment or replacement for rooftop water tanks.', 1900.00, 'per tank', 5),
      ('Electrical', 3, 'Ceiling Fan Repair and Balancing', 'Inspection of a noisy or slow ceiling fan, including basic balancing.', 1800.00, 'per fan', 0),
      ('Electrical', 3, 'LED Light and Switch Installation', 'Installation of customer-supplied LED lighting and wall switches.', 1200.00, 'per point', 1),
      ('Electrical', 3, 'Circuit Breaker Fault Inspection', 'Safe inspection of a tripping household breaker and connected circuit.', 2500.00, 'per visit', 2),
      ('Electrical', 3, 'Room Wiring Troubleshooting', 'Diagnosis of a faulty room circuit and minor accessible wiring repairs.', 2200.00, 'per visit', 3),
      ('Electrical', 3, 'Exhaust Fan Installation', 'Fitting and testing a customer-supplied bathroom or kitchen exhaust fan.', 2000.00, 'per fan', 4),
      ('Electrical', 3, 'UPS and Battery Wiring Check', 'Inspection of household UPS wiring and visible battery connections.', 1800.00, 'per visit', 5),
      ('Carpentry', 4, 'Door Alignment and Lock Repair', 'Adjustment of a sticking wooden door and basic lock fitting.', 1800.00, 'per door', 0),
      ('Carpentry', 4, 'Custom Wall Shelf Installation', 'Measurement and fitting of a customer-supplied shelf on a suitable wall.', 1500.00, 'per shelf', 1),
      ('Carpentry', 4, 'Wardrobe Hinge and Handle Repair', 'Repair or replacement of common wardrobe hinges and handles.', 1400.00, 'per visit', 2),
      ('Carpentry', 4, 'Dining Chair Joint Repair', 'Tightening and repair of loose wooden dining chair joints.', 1200.00, 'per chair', 3),
      ('Carpentry', 4, 'Kitchen Cabinet Door Adjustment', 'Alignment of cabinet doors and adjustment of hinges and catches.', 1600.00, 'per kitchen', 4),
      ('Carpentry', 4, 'Custom Bedside Table Build', 'Made-to-measure bedside table; material and finish agreed before work.', 8500.00, 'per unit', 5),
      ('Painting', 5, 'Two-Room Interior Repaint', 'Surface preparation and repainting of two standard rooms with agreed finish.', 18000.00, 'per project', 0),
      ('Painting', 5, 'Bedroom Wall Touch-up', 'Patch preparation and matching paint touch-up for a bedroom wall.', 4500.00, 'per wall', 1),
      ('Painting', 5, 'Exterior Gate Repainting', 'Sanding and repainting of a standard metal house gate.', 6500.00, 'per gate', 2),
      ('Painting', 5, 'Ceiling Whitewash Service', 'Preparation and whitewash of a typical residential room ceiling.', 5500.00, 'per room', 3),
      ('Painting', 5, 'Small Shopfront Repaint', 'Preparation and repainting of a compact shopfront with selected colors.', 12000.00, 'per project', 4),
      ('Painting', 5, 'Feature Wall Paint Finish', 'Preparation and decorative paint finish for one interior feature wall.', 7500.00, 'per wall', 5),
      ('House Cleaning', 6, 'Two-Bedroom Apartment Clean', 'Routine cleaning of bedrooms, lounge, kitchen and one bathroom.', 3000.00, 'per visit', 0),
      ('House Cleaning', 6, 'Deep Clean Before Eid', 'Detailed household clean covering reachable surfaces and floors.', 5200.00, 'per home', 1),
      ('House Cleaning', 6, 'Kitchen Cabinet Interior Clean', 'Customer empties cabinets before interior and front cleaning.', 2100.00, 'per kitchen', 2),
      ('House Cleaning', 6, 'Washroom Tile and Grout Clean', 'Focused scrub of washroom tile, grout and common water marks.', 1700.00, 'per bathroom', 3),
      ('House Cleaning', 6, 'Post-Guests Home Refresh', 'Quick reset of lounge, kitchen and guest washroom after a gathering.', 2400.00, 'per visit', 4),
      ('House Cleaning', 6, 'Monthly Maid Service Visit', 'Scheduled monthly maintenance clean for a small household.', 2600.00, 'per visit', 5),
      ('Carpet Cleaning', 7, 'Living Room Carpet Wash', 'On-site cleaning for a standard living room carpet, subject to fabric check.', 3200.00, 'per carpet', 0),
      ('Carpet Cleaning', 7, 'Bedroom Carpet Deep Clean', 'Deep vacuum and appropriate wash for one bedroom carpet.', 2500.00, 'per carpet', 1),
      ('Carpet Cleaning', 7, 'Prayer Rug Wash and Dry', 'Gentle cleaning of household prayer rugs with material-appropriate care.', 600.00, 'per rug', 2),
      ('Carpet Cleaning', 7, 'Stair Runner Carpet Clean', 'Cleaning of a standard residential stair runner and landing.', 3800.00, 'per staircase', 3),
      ('Carpet Cleaning', 7, 'Office Carpet Spot Treatment', 'Treatment of common spots on a small office carpet.', 4500.00, 'per room', 4),
      ('Carpet Cleaning', 7, 'Carpet Odour Refresh', 'Vacuuming and odour treatment for one household carpet.', 1800.00, 'per carpet', 5),
      ('Window Cleaning', 8, 'Apartment Window Inside Clean', 'Interior glass cleaning for standard apartment windows.', 1600.00, 'per visit', 0),
      ('Window Cleaning', 8, 'Balcony Glass and Track Clean', 'Cleaning reachable balcony glass panels, frames and tracks.', 2200.00, 'per balcony', 1),
      ('Window Cleaning', 8, 'Shopfront Glass Cleaning', 'Streak-free cleaning of a small ground-floor shopfront.', 1800.00, 'per frontage', 2),
      ('Window Cleaning', 8, 'Mosquito Net Wash', 'Careful cleaning of removable household window mosquito nets.', 500.00, 'per net', 3),
      ('Window Cleaning', 8, 'Solar Room Window Package', 'Cleaning of reachable windows in a standard residential room.', 1200.00, 'per room', 4),
      ('Window Cleaning', 8, 'Window Frame Dust Removal', 'Dust and grime removal from reachable window frames and sills.', 900.00, 'per room', 5),
      ('Leak Repair', 9, 'Kitchen Under-Sink Leak Fix', 'Repair of common trap, connector or tap leaks below a kitchen sink.', 1900.00, 'per visit', 0),
      ('Leak Repair', 9, 'Bathroom Shower Leak Inspection', 'Inspection of shower fittings and repair of accessible fixture leaks.', 2100.00, 'per visit', 1),
      ('Leak Repair', 9, 'Concealed Leak Assessment', 'Initial non-destructive assessment of suspected wall or floor leakage.', 3500.00, 'per assessment', 2),
      ('Leak Repair', 9, 'Water Line Joint Resealing', 'Resealing of an accessible household water-line joint.', 1600.00, 'per joint', 3),
      ('Leak Repair', 9, 'Roof Pipe Drip Repair', 'Repair of an accessible rooftop pipe drip after leak source inspection.', 2400.00, 'per visit', 4),
      ('Leak Repair', 9, 'Toilet Base Leak Check', 'Inspection and basic resealing assessment around a toilet base.', 2000.00, 'per visit', 5),
      ('Drain Cleaning', 10, 'Kitchen Drain Block Removal', 'Clearing a common kitchen sink blockage and checking water flow.', 1800.00, 'per drain', 0),
      ('Drain Cleaning', 10, 'Bathroom Floor Trap Cleaning', 'Cleaning a slow bathroom floor trap using domestic plumbing tools.', 1500.00, 'per drain', 1),
      ('Drain Cleaning', 10, 'Outdoor Gully Drain Clearing', 'Clearing leaves and common debris from an accessible outdoor gully.', 2200.00, 'per drain', 2),
      ('Drain Cleaning', 10, 'Wash Basin Waste Pipe Clean', 'Cleaning a blocked basin waste pipe and testing drainage.', 1400.00, 'per basin', 3),
      ('Drain Cleaning', 10, 'Laundry Drain Line Service', 'Inspection and clearing of a household washing machine drain line.', 1900.00, 'per visit', 4),
      ('Drain Cleaning', 10, 'Pre-Monsoon Drain Check', 'Basic inspection and clearing of accessible household drains.', 2800.00, 'per home', 5),
      ('Pipe Installation', 11, 'New Kitchen Water Line', 'Installation of an accessible kitchen water line; materials quoted separately.', 3200.00, 'per line', 0),
      ('Pipe Installation', 11, 'Bathroom Shower Pipe Fitting', 'Fitting a customer-selected shower pipe and checking connections.', 2400.00, 'per fixture', 1),
      ('Pipe Installation', 11, 'Washing Machine Inlet Point', 'Installation of an accessible washing machine water inlet point.', 2800.00, 'per point', 2),
      ('Pipe Installation', 11, 'Garden Tap Pipe Extension', 'Short outdoor pipe extension and tap fitting for a home garden.', 3500.00, 'per project', 3),
      ('Pipe Installation', 11, 'Water Filter Connection Pipe', 'Connection piping for a household water filter supplied by customer.', 1800.00, 'per unit', 4),
      ('Pipe Installation', 11, 'PVC Waste Pipe Replacement', 'Replacement of a short accessible domestic PVC waste pipe section.', 2600.00, 'per section', 5),
      ('Wiring', 12, 'Single Room Wiring Repair', 'Troubleshooting and minor repair of accessible single-room wiring.', 2500.00, 'per room', 0),
      ('Wiring', 12, 'New Socket Point Wiring', 'Installation wiring for one socket point after a safety check.', 2200.00, 'per point', 1),
      ('Wiring', 12, 'Kitchen Appliance Circuit Check', 'Inspection of the visible circuit serving a kitchen appliance.', 2100.00, 'per visit', 2),
      ('Wiring', 12, 'Main Board Wire Tightening', 'Inspection and safe tightening of accessible distribution board terminals.', 2800.00, 'per visit', 3),
      ('Wiring', 12, 'Outdoor Light Wiring Run', 'Short protected wiring run for a customer-supplied outdoor light.', 3200.00, 'per run', 4),
      ('Wiring', 12, 'Earthing Continuity Test', 'Basic earthing continuity check at accessible household points.', 2000.00, 'per visit', 5),
      ('Light Installation', 13, 'Pendant Light Installation', 'Fitting and testing a customer-supplied pendant light.', 1800.00, 'per light', 0),
      ('Light Installation', 13, 'LED Panel Ceiling Fit', 'Installation of a customer-supplied LED ceiling panel.', 1500.00, 'per panel', 1),
      ('Light Installation', 13, 'Outdoor Security Light Fit', 'Mounting and connection of a customer-supplied security light.', 2200.00, 'per light', 2),
      ('Light Installation', 13, 'Kitchen Under-Cabinet Lights', 'Installation of low-voltage under-cabinet lights supplied by customer.', 2500.00, 'per run', 3),
      ('Light Installation', 13, 'Chandelier Assembly and Fit', 'Assembly and fitting of a household chandelier after weight check.', 4500.00, 'per fixture', 4),
      ('Light Installation', 13, 'Staircase Sensor Light Setup', 'Installation of a customer-supplied sensor light at an accessible point.', 2300.00, 'per point', 5),
      ('Fan Repair', 14, 'Ceiling Fan Capacitor Replacement', 'Diagnosis and replacement of a common ceiling fan capacitor.', 1500.00, 'per fan', 0),
      ('Fan Repair', 14, 'Fan Bearing Noise Service', 'Inspection and servicing of a noisy household ceiling fan.', 1900.00, 'per fan', 1),
      ('Fan Repair', 14, 'Pedestal Fan Motor Check', 'Basic diagnosis and repair estimate for a pedestal fan motor.', 1600.00, 'per fan', 2),
      ('Fan Repair', 14, 'Exhaust Fan Cleaning and Repair', 'Cleaning and basic repair of an accessible exhaust fan.', 1800.00, 'per fan', 3),
      ('Fan Repair', 14, 'Ceiling Fan Regulator Replacement', 'Replacement and test of a customer-selected fan regulator.', 1200.00, 'per regulator', 4),
      ('Fan Repair', 14, 'Fan Installation and Testing', 'Installation of a customer-supplied ceiling fan at an existing point.', 2000.00, 'per fan', 5),
      ('Furniture Making', 15, 'Custom Sheesham Side Table', 'Made-to-order side table with agreed dimensions and wood finish.', 12500.00, 'per unit', 0),
      ('Furniture Making', 15, 'Simple Study Desk Build', 'Custom study desk for a home, with finish agreed before work.', 18500.00, 'per unit', 1),
      ('Furniture Making', 15, 'Compact Shoe Rack Fabrication', 'Made-to-measure entry shoe rack for a typical Pakistani home.', 9500.00, 'per unit', 2),
      ('Furniture Making', 15, 'Wooden Bookshelf Build', 'Custom bookshelf made to fit a customer''s wall and storage needs.', 16000.00, 'per unit', 3),
      ('Furniture Making', 15, 'TV Console Cabinet Making', 'Low TV console with agreed shelves, size and surface finish.', 22000.00, 'per unit', 4),
      ('Furniture Making', 15, 'Single-Bed Storage Box Build', 'Made-to-measure under-bed storage box with simple finish.', 11000.00, 'per unit', 5),
      ('Door Repair', 16, 'Main Door Lock Alignment', 'Adjustment of a misaligned lock and strike plate on a house door.', 1800.00, 'per door', 0),
      ('Door Repair', 16, 'Bedroom Door Hinge Replacement', 'Replacement of worn hinges and door alignment check.', 1500.00, 'per door', 1),
      ('Door Repair', 16, 'Door Handle and Latch Repair', 'Repair or fitting of a standard interior door handle and latch.', 1200.00, 'per door', 2),
      ('Door Repair', 16, 'Wooden Door Edge Repair', 'Minor repair to a swollen or chipped wooden door edge.', 2200.00, 'per door', 3),
      ('Door Repair', 16, 'Sliding Door Roller Service', 'Adjustment or replacement of common sliding-door rollers.', 2400.00, 'per door', 4),
      ('Door Repair', 16, 'Door Closer Installation', 'Installation of a customer-supplied closer on a suitable door.', 2800.00, 'per unit', 5),
      ('Custom Shelves', 17, 'Floating Lounge Shelf', 'Measurement and installation of one floating lounge shelf.', 2200.00, 'per shelf', 0),
      ('Custom Shelves', 17, 'Kitchen Spice Shelf Set', 'Compact wall-mounted spice shelves for a home kitchen.', 3500.00, 'per set', 1),
      ('Custom Shelves', 17, 'Bathroom Corner Shelf Fit', 'Installation of a customer-supplied bathroom corner shelf.', 1400.00, 'per shelf', 2),
      ('Custom Shelves', 17, 'Study Room Book Shelves', 'Custom wall shelving for books and study materials.', 7800.00, 'per project', 3),
      ('Custom Shelves', 17, 'Laundry Utility Shelf', 'Moisture-suitable utility shelf for a laundry area.', 3200.00, 'per shelf', 4),
      ('Custom Shelves', 17, 'Shop Display Wall Shelves', 'Basic wall display shelving for a small local shop.', 9500.00, 'per project', 5),
      ('Interior Painting', 18, 'Single Bedroom Repaint', 'Preparation and repainting of one standard bedroom.', 9500.00, 'per room', 0),
      ('Interior Painting', 18, 'Lounge Accent Wall Finish', 'Preparation and repainting of one lounge accent wall.', 6500.00, 'per wall', 1),
      ('Interior Painting', 18, 'Kitchen Washable Paint Coat', 'Washable finish repaint for a standard residential kitchen.', 8500.00, 'per kitchen', 2),
      ('Interior Painting', 18, 'Stairwell Interior Repaint', 'Repainting of an accessible residential stairwell and landing.', 14500.00, 'per project', 3),
      ('Interior Painting', 18, 'Small Office Interior Refresh', 'Repainting of a compact office room with agreed colors.', 12000.00, 'per room', 4),
      ('Interior Painting', 18, 'Rental Unit Touch-up Package', 'Touch-up painting for a small rental unit before handover.', 7500.00, 'per visit', 5),
      ('Exterior Painting', 19, 'Front Boundary Wall Repaint', 'Preparation and repainting of a standard front boundary wall.', 13500.00, 'per project', 0),
      ('Exterior Painting', 19, 'Balcony Exterior Wall Coat', 'Weather-suitable repaint of a small residential balcony wall.', 7000.00, 'per wall', 1),
      ('Exterior Painting', 19, 'Metal Gate Primer and Paint', 'Surface preparation, primer and paint for a standard metal gate.', 7800.00, 'per gate', 2),
      ('Exterior Painting', 19, 'Shop Shutter Repaint', 'Preparation and repainting of a small shop shutter.', 10500.00, 'per shutter', 3),
      ('Exterior Painting', 19, 'Exterior Window Frame Paint', 'Repainting of reachable exterior window frames.', 2500.00, 'per window', 4),
      ('Exterior Painting', 19, 'Veranda Wall Weather Coat', 'Weather-resistant paint application on a typical veranda wall.', 8500.00, 'per project', 5),
      ('Wallpaper Installation', 20, 'Bedroom Feature Wallpaper Fit', 'Installation of customer-supplied wallpaper on one feature wall.', 5500.00, 'per wall', 0),
      ('Wallpaper Installation', 20, 'Lounge Wallpaper Panel Setup', 'Wallpaper fitting for a measured lounge wall section.', 6800.00, 'per wall', 1),
      ('Wallpaper Installation', 20, 'Kids Room Wallpaper Installation', 'Careful fitting of customer-supplied wallpaper in a child''s room.', 6200.00, 'per room', 2),
      ('Wallpaper Installation', 20, 'Wallpaper Seam Repair', 'Repair and re-adhesion of loose wallpaper seams in one room.', 1800.00, 'per visit', 3),
      ('Wallpaper Installation', 20, 'Small Office Wallpaper Fit', 'Installation of customer-supplied wallpaper in a compact office.', 7500.00, 'per room', 4),
      ('Wallpaper Installation', 20, 'Old Wallpaper Removal', 'Careful removal of wallpaper from one standard room wall.', 3200.00, 'per wall', 5)
),
resolved AS (
  SELECT a.professional_id,c.id AS category_id,l.category_name,
    l.service_name,l.description,l.price,l.unit
  FROM listing_data AS l
  JOIN expected_categories AS ec USING(category_name,category_order)
  JOIN public.service_categories AS c ON c.name=l.category_name
  JOIN demo_accounts AS a
    ON a.account_index=((l.category_order*6+l.listing_index)%30)
)
SELECT r.professional_id,r.category_id,r.category_name,r.service_name,
  r.description,r.price,'PKR'::char(3) AS currency_code,r.unit,
  TRUE AS is_active
FROM resolved AS r;

DO $seed_conflict_check$
DECLARE
  v_professional_id uuid;
  v_category_name text;
  v_service_name text;
BEGIN
  IF (SELECT count(*) FROM _servo_demo_expected_services) <> 120
    OR (SELECT count(DISTINCT (professional_id,category_id,service_name))
        FROM _servo_demo_expected_services) <> 120
    OR (SELECT count(DISTINCT category_id) FROM _servo_demo_expected_services) <> 20
    OR EXISTS (
      SELECT category_id FROM _servo_demo_expected_services
      GROUP BY category_id HAVING count(*) <> 6
    ) THEN
    RAISE EXCEPTION 'Resolved demo catalog must contain 120 rows, six in each of 20 categories';
  END IF;

  SELECT e.professional_id,e.category_name,e.service_name
  INTO v_professional_id,v_category_name,v_service_name
  FROM _servo_demo_expected_services AS e
  JOIN public.services AS s
    ON s.professional_id=e.professional_id
   AND s.service_name=e.service_name
  GROUP BY e.professional_id,e.category_name,e.service_name
  HAVING count(*) > 1 OR bool_or(
    s.category_id IS DISTINCT FROM e.category_id
    OR s.category_name IS DISTINCT FROM e.category_name
    OR s.unit IS DISTINCT FROM e.unit
    OR s.description IS DISTINCT FROM e.description
    OR s.price IS DISTINCT FROM e.price
    OR s.currency_code IS DISTINCT FROM e.currency_code
    OR s.is_active IS DISTINCT FROM TRUE
  )
  LIMIT 1;

  IF FOUND THEN
    RAISE EXCEPTION 'Conflicting existing demo listing for professional %, category %, service %; no listing was changed',
      v_professional_id,v_category_name,v_service_name;
  END IF;
END;
$seed_conflict_check$;

INSERT INTO public.services (
  professional_id,category_id,category_name,service_name,description,
  price,currency_code,unit,is_active
)
SELECT e.professional_id,e.category_id,e.category_name,e.service_name,
  e.description,e.price,e.currency_code,e.unit,e.is_active
FROM _servo_demo_expected_services AS e
WHERE NOT EXISTS (
  SELECT 1 FROM public.services AS existing
  WHERE existing.professional_id=e.professional_id
    AND existing.service_name=e.service_name
);

DO $seed_verify$
DECLARE
  v_invalid_count integer;
BEGIN
  SELECT count(*) INTO v_invalid_count
  FROM _servo_demo_expected_services AS e
  WHERE (
    SELECT count(*) FROM public.services AS s
    WHERE s.professional_id=e.professional_id
      AND s.service_name=e.service_name
  ) <> 1
  OR NOT EXISTS (
    SELECT 1
    FROM public.services AS s
    JOIN public.profiles AS p ON p.id=s.professional_id
    JOIN public.professionals AS pr ON pr.profile_id=s.professional_id
    JOIN public.account_controls AS ac ON ac.profile_id=s.professional_id
    JOIN auth.users AS u ON u.id=s.professional_id
    JOIN public.service_categories AS c ON c.id=s.category_id
    WHERE s.professional_id=e.professional_id
      AND s.category_id=e.category_id
      AND s.category_name=e.category_name
      AND s.service_name=e.service_name
      AND s.description IS NOT DISTINCT FROM e.description
      AND s.price IS NOT DISTINCT FROM e.price
      AND s.currency_code IS NOT DISTINCT FROM e.currency_code
      AND s.unit IS NOT DISTINCT FROM e.unit
      AND s.is_active IS TRUE
      AND p.role='professional'
      AND p.city IN ('Lahore','Karachi','Islamabad','Rawalpindi','Faisalabad','Sahiwal')
      AND NOT ac.is_disabled
      AND u.raw_app_meta_data ->> 'servo_demo_seed'='servo-final-project-v1'
      AND c.name=e.category_name
  );

  IF v_invalid_count <> 0 THEN
    RAISE EXCEPTION 'Demo service seed verification failed for % of 120 expected listings; transaction must be rolled back',
      v_invalid_count;
  END IF;
END;
$seed_verify$;

SELECT count(*) AS verified_demo_listing_count
FROM _servo_demo_expected_services;
COMMIT;
