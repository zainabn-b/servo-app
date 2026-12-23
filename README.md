# ServO – Supabase-only Flutter project

ServO is a Flutter app backed by Supabase Auth and PostgreSQL. It keeps the ice-blue, teal and sky-blue interface and includes customer, professional and admin workflows.

## Included modules

- Customer: Supabase login/signup, live category/service browsing, direct bookings, customer-post requests, booking history, application acceptance, reviews, notifications and Profile.
- Professional: Supabase login, live Dashboard, incoming requests/applications, assigned orders, My Services listing creation/editing/activation/deactivation and Profile.
- Admin: Supabase login and management screens for Dashboard, Manage Customers, Manage Technicians, Manage Orders, Reports & Analytics, Badge Requests, Reports Management, Manage Services, Warnings, Warranty Claims, Customer Reviews, Service Warranties, Notifications, Settings, Admin Profile and Logout.
- Booking lifecycle: arrival PIN verification, technician arrival, work-completion submission, customer Done/issue response, per-booking digital warranty, customer history and reviews/ratings.

## Backend

- Supabase Auth is the only authentication provider used by the active app.
- Supabase PostgreSQL is the only database used by the active app.
- Firebase packages, Firebase web messaging worker, Android Firebase Gradle plugin/dependencies and Firebase-dependent legacy Dart screens have been removed.
- SQL initial migration: `supabase/migrations/20261124000000_servo_initial_schema.sql`.
- The hosted database audit supplied for this project confirms PKR defaults/checks and PKR order RPC behavior. The initial local migration is historical and contains USD-era definitions.
- RLS and restricted grants are included. Admin-only actions use SQL RPCs.

Read `supabase/README.md` before applying any SQL. The hosted schema has arrival-verification, digital-warranty and legacy-completion prerequisite tables. The account-ID and onboarding migrations were applied and verified, followed by booking-completion, review-read-scope, and explicit workflow-status migrations; their RPCs, status constraints, review policy and warranty-view fields were verified in Supabase SQL Editor. The problem-attachment migration remains local only. Do not apply the historical PKR migration to the audited hosted database. Create an Admin Auth user using the secure instructions there; no Admin credentials are hard-coded.

## Run locally in VS Code (Windows PowerShell)

```powershell
flutter clean
flutter pub get
flutter analyze --no-pub
flutter run -d chrome --dart-define-from-file=supabase.env.json
```

Create the ignored local `supabase.env.json` file with `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` values. Never use a Supabase secret/service-role key in a client app.

## Web deployment

The GitHub Actions workflow builds Flutter Web for GitHub Pages. Configure repository Actions variables named `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`; the workflow passes them as Flutter compile-time defines. The publishable key is designed to be present in a browser client, while database access remains protected by Supabase RLS. Do not configure or expose the service-role key in GitHub Actions or the web client.

Authenticated end-to-end booking lifecycle and Storage policy behavior have not been runtime-tested against the hosted project.

## Validation limits

An authenticated customer/technician session was not available for a live end-to-end booking test. The workflow is therefore not claimed as runtime-tested from PIN through customer confirmation and review.

The admin UI provides dashboard counts, profile lists, orders, reports, badge decisions, service visibility, warnings, notifications and settings. Admin Customer and Technician views now load live account rows through the admin RPC and link to management pages; they are read-only account views, not role impersonation or full customer/technician workflow access. Verification review and account reactivation are not currently exposed as client actions. Push notifications are not configured; the app displays Supabase notification rows.

The Admin views do not create fake orders, ratings, requests or profile activity. CV/resume upload and secure Admin CV viewing still need a private Storage bucket, upload UI, and hosted RLS setup. Three marked classroom Auth accounts and bookable services (IDs 1006–1008) are hosted. Auth users 1009–1011 exist but are not technician profiles; 1012–1025 have not been created. The `admin-technicians` Edge Function is not deployed, and no test customer bookings or fake request history have been inserted.
