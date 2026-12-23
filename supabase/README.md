# ServO Supabase-only backend

This project uses **Supabase Auth + PostgreSQL + Row Level Security** for Customer, Technician (`professional`) and Admin accounts. Firebase Authentication, Firestore, Firebase Analytics and Firebase Cloud Messaging are not used by the redesigned runtime.

## Database migration

The historical initial schema is in:

`supabase/migrations/20261124000000_servo_initial_schema.sql`

It creates the role/profile model, service categories, services, orders, order applications, reviews, reports, badge requests, professional verification metadata, warnings, notifications, order activity, admin audit log, customer addresses, saved services and platform settings. This initial migration has historical USD currency definitions and must not be used to recreate an existing hosted database.

The hosted audit supplied for this project confirmed PKR defaults/checks on services, orders and applications, PKR platform settings, and PKR behavior in the order RPCs. Do **not** apply `20261209221000_servo_enable_pkr_currency.sql` to that audited hosted database.

These existing migrations were manually applied and verified in Supabase SQL Editor on December 13, 2026, as confirmed by the project owner:

- `20261213000000_servo_customer_cancel_order.sql` adds the authenticated customer-cancel RPC, closing outstanding applications and recording activity/notifications.
- `20261213001000_servo_professional_select_own_services.sql` lets an active professional read their own inactive services without changing visibility for other users.
- `20261213002000_servo_restore_service_active_status.sql` restores the service active-status field and its secured workflow.

The order-attachment migration remains local only and has not been executed:

- `20261213004000_servo_order_problem_attachments.sql` configures a private order-attachment bucket, scoped Storage policies, and attachment metadata registration.

The hosted schema audit in the current session found the arrival-verification table, digital warranty table/view, and legacy-completion approval tables already present. This is object-level evidence; it does not establish when every historical migration was installed.

The customer/technician account-ID migration (`20261224000000_servo_customer_technician_account_ids.sql`) and technician onboarding/approval migration (`20261225000000_servo_professional_onboarding_approval.sql`) were applied to the hosted Supabase project. The onboarding migration returned success in SQL Editor, and an `information_schema.columns` query verified `customer_number`, `professional_number`, profile `area`/`is_test_account`, professional `base_price`/`approval_status`/`availability_status`/`skills`, and order `service_hours`.

The booking completion workflow migration (`20261226000000_servo_booking_completion_confirmation.sql`) was applied in SQL Editor after checking its prerequisite tables and the current status constraints. It adds arrival/completion/confirmation timestamps, the `awaiting_customer_confirmation` status, PIN-gated technician arrival confirmation, technician completion submission, customer Done/issue RPCs, and one-per-booking digital warranty numbers/terms. A follow-up information-schema/catalog query verified the new order columns, RPCs, status constraint, and warranty-view columns. The review read-scope migration (`20261226010000_servo_review_read_scope.sql`) was also applied: active customers can read professional reviews, while professionals can read only their own.

The workflow-status migration (`20261226020000_servo_order_workflow_status.sql`) was applied. An `orders.workflow_status` trigger now records `assigned`, `arrival_pin_verified`, `arrived`, `awaiting_customer_confirmation`, and terminal states on each booking row. Verification found the column and trigger, and the hosted order table currently has one booking at `arrival_pin_verified`; it was not advanced because the real service completion could not be observed. No hosted booking lifecycle was exercised end to end in this session.

Review every remaining local-only migration listed above against the actual hosted schema, function definitions, Storage policies, and installed extensions before applying it. Their backend behavior has not been runtime-tested against the hosted database. The project does not include a service-role key or CNIC encryption key.

### Apply it

The initial schema is for a fresh database only. Do not run it or any forward migration blindly against an existing project. Review the current hosted schema, policies, and function definitions first, then apply only migrations that are confirmed missing.

Do not run it repeatedly on a database where these objects already exist. This file is an initial migration, not an idempotent reset script.

## Create the first Admin account

Public signup is intentionally restricted to `customer` and `professional`. Never allow users to self-select the `admin` role.

1. In Supabase Dashboard, open **Authentication → Users → Add user** and create the administrator with the email/password you choose. Confirm the user is created.
2. Copy that user's UUID.
3. In **SQL Editor**, run the following after replacing `ADMIN_AUTH_USER_UUID` with the new Auth user's UUID:

```sql
BEGIN;
UPDATE public.profiles
SET role = 'admin'
WHERE id = 'ADMIN_AUTH_USER_UUID'::uuid;
DELETE FROM public.customers
WHERE profile_id = 'ADMIN_AUTH_USER_UUID'::uuid;
DELETE FROM public.professionals
WHERE profile_id = 'ADMIN_AUTH_USER_UUID'::uuid;
COMMIT;
```

4. Verify `profiles.role` is `admin` for that UUID.
5. Log in from the ServO welcome screen using **Admin Login** and the same Auth email/password.

This bootstrap SQL is for a brand-new admin account only. Do not convert an existing customer/technician who already owns orders or services because foreign-key relationships may prevent deleting their role extension. The project also includes a service-role-only `provision_admin_profile(uuid)` function for a trusted server-side provisioning workflow.

## Flutter setup

The Flutter client reads the Supabase URL and publishable key from compile-time defines. A publishable key is intended for client apps; never put a secret/service-role key in Flutter, `.env` bundled into the app, or source control.

Run from the project root:

```powershell
flutter clean
flutter pub get
flutter analyze
flutter run -d chrome --dart-define-from-file=supabase.env.json
```

## Current implementation and validation notes

- Login/signup, role routing and session restoration use Supabase Auth.
- Customer browsing, direct orders, customer-post applications, reviews, booking history and notifications use Supabase data/RPCs. Professional dashboard, requests and services also query Supabase.
- Admin screens use live records and provide account invitations, technician approval, service visibility, booking monitoring, reports, and warranty review. Deploy `supabase/functions/admin-technicians` to support secure technician invitations without passwords in the client.
- Existing Firebase-based legacy Dart screens have been removed from the active project. The old Firestore data is not automatically copied into Supabase. If you need that data, export and migrate it separately with a reviewed mapping.
- No real Admin email/password is hard-coded in this ZIP. Create the Admin Auth user in your own Supabase project using the steps above.
- Login email alerts are not configured. Add a trusted email provider and server-side Auth hook/Edge Function before promising an email for each login; the Flutter app does not send authentication emails itself.
- Validation after the booking workflow changes: `flutter pub get` succeeded, `flutter analyze --no-pub` reported no issues, and `flutter test --no-pub` passed all 12 tests. These checks do not replace an authenticated booking lifecycle test against the hosted project.

### Real technician onboarding setup

The fictional technician examples from the design brief are not inserted into Auth or displayed as real technicians. Actual technicians can register with their own contact details, city, area, experience, and skills. Every new professional starts pending and stays hidden from customers until their email is verified and an Admin approves them. They then publish their own PKR hourly services in the Technician Panel.

For Admin invitations, deploy `admin-technicians` with `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `SUPABASE_SERVICE_ROLE_KEY` as Edge Function secrets. Optionally set `SERVO_AUTH_REDIRECT_URL` to the allow-listed ServO web/deep-link URL so invite links return to the app. The service-role secret must only exist in Supabase Edge Function secrets. Review and manually apply `20261225000000_servo_professional_onboarding_approval.sql` before using approval, area search, availability, or hourly booking totals.

### Classroom test technicians

`demo/servo_customer_panel_technicians.json` contains 20 **fictional test profiles**, with the requested account IDs 1006–1025. Their email addresses use `example.com` and cannot receive email. Supply any test password through the private `SERVO_DEMO_PASSWORD` operator environment variable; do not commit or reuse test credentials.

After applying the account ID and onboarding migrations, set `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` in a private PowerShell session, then run `scripts/seed_demo_technicians.ps1`. The script refuses to modify unmarked accounts, confirms the emails for test sign-in, and marks the profiles. It sets an initial PKR hourly price of 1,500 for test listings. Then run `demo/seed_customer_panel_services.sql` in SQL Editor. The customer panel will show these 20 approved, available technicians, and customer bookings go through the app's normal `create_direct_order_with_hours` flow. Existing request/history rows should be created by actual customer bookings.

Current hosted test-account status: Auth users `technician1006@example.com` through `technician1008@example.com` were converted to marked professional profiles with matching display names. IDs 1006–1008, approval/availability, and one PKR 1,500/hour service per profile were verified in SQL Editor. Auth users `technician1009@example.com` through `technician1011@example.com` exist but have not been converted to technician profiles or given services; IDs 1012–1025 have not been created. These `example.com` accounts are test-only; their auto-confirmed Auth state is not real email verification. No hosted end-to-end customer booking was confirmed.

Never place the service-role key in the Flutter app, a tracked file, or a shared screenshot. New technician signup still creates a pending profile; the Admin must review the profile after the technician verifies a real email.
