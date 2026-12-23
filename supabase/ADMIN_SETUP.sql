-- ONE-TIME ADMIN BOOTSTRAP
-- 1) First create the Admin Auth user in Supabase Dashboard > Authentication > Users.
-- 2) Copy that new user's UUID and replace the placeholder below.
-- 3) Run this query in Supabase SQL Editor.
-- Use only for a brand-new account that has no orders/services attached.

BEGIN;

UPDATE public.profiles
SET role = 'admin'
WHERE id = 'ADMIN_AUTH_USER_UUID'::uuid;

DELETE FROM public.customers
WHERE profile_id = 'ADMIN_AUTH_USER_UUID'::uuid;

DELETE FROM public.professionals
WHERE profile_id = 'ADMIN_AUTH_USER_UUID'::uuid;

COMMIT;

-- Verify:
-- SELECT id, role, name FROM public.profiles
-- WHERE id = 'ADMIN_AUTH_USER_UUID'::uuid;
