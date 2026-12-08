# ShareTrip 2.0

Flutter student and driver app with Supabase authentication, database workflows, and Edge Functions.

## What changed

- Student registration now requires a saved home pickup address and map pin.
- Students pin pickup and destination points, choose Motorcycle, Tricycle, or Shuttle, and set the full passenger count.
- Ride requests are created through an Edge Function that obtains road distance from a routing service. Fare is calculated on the server from the active admin tariff.
- Drivers no longer set prices or browse available students. The backend offers each request to the nearest eligible verified driver, one at a time, with a 20-second response window.
- Drivers can accept or reject. A rejected or expired request moves to the next eligible driver.
- A student can have only one pending or active booking. Driver capacity is checked against the passenger count.
- Drivers must mark arrival, and the student must confirm boarding before the driver can start the ride.
- Students and drivers can rate each other after a completed ride.
- Admin portal manages tariffs, verifies drivers, and displays course/program usage analytics with date filters.
- Driver fuel-saving figures are explicitly estimates and require admin-configured vehicle efficiency and fuel price.

## 1. Create the new Supabase project

1. Create a new Supabase project.
2. Open **SQL Editor** and run migrations `001_sharetrip_v2.sql` through `005_saved_places.sql` in numerical order. For the already-configured hosted project, migration 004 has already been applied; run only the new `005_saved_places.sql`.
3. In Authentication settings, configure email confirmation / OTP to match the existing app flow.
4. Deploy the Edge Functions:

   ```bash
   supabase functions deploy create-ride-request
   supabase functions deploy expire-dispatches --no-verify-jwt
   ```

5. Set Edge Function secrets:

   ```bash
   supabase secrets set SUPABASE_URL="YOUR_PROJECT_URL"
   supabase secrets set SUPABASE_ANON_KEY="YOUR_PUBLISHABLE_OR_ANON_KEY"
   supabase secrets set SUPABASE_SERVICE_ROLE_KEY="YOUR_SERVICE_ROLE_KEY"
   supabase secrets set DISPATCH_CRON_SECRET="A_LONG_RANDOM_SECRET"
   ```

   The service-role key must remain in Supabase secrets. Never put it in Flutter code.

6. Set `ROUTING_BASE_URL` only if using a routing provider other than the public OSRM demo service. The public OSRM endpoint is suitable for development/testing, not a production traffic guarantee.
7. Create an admin account through Supabase Auth, then promote its profile in SQL Editor:

   ```sql
   update public.profiles
   set role = 'admin'
   where id = 'AUTH_USER_UUID';
   ```

8. Sign in through the Administrator role and enter the approved tariff values for Motorcycle, Tricycle, and Shuttle. Do not activate a tariff until its figures match the study's approved schedule.
9. Verify driver accounts in the Admin > Drivers tab. Unverified drivers cannot go online or receive dispatches.
10. Configure a trusted scheduler to POST to the `expire-dispatches` Edge Function every few seconds, sending `x-cron-secret: YOUR_DISPATCH_CRON_SECRET`. The student app also checks for expired offers while a booking is being searched, but a server-side schedule is needed when clients are closed.

## 2. Run the Flutter app

From the project root:

```bash
flutter pub get
flutter run --dart-define=SUPABASE_URL="YOUR_PROJECT_URL" --dart-define=SUPABASE_ANON_KEY="YOUR_PUBLISHABLE_OR_ANON_KEY"
```

Only the Supabase project URL and publishable/anon key belong in the Flutter app. The service-role key stays server-side.

## Important implementation notes

- The route distance used for fare calculation comes from the routing Edge Function. Driver proximity ranking uses straight-line GPS distance to order nearby eligible drivers.
- Fuel savings are an estimate comparing one shared ride with separate passenger trips. It is not a measured fuel sensor reading.
- The dispatch timeout is 20 seconds. The server-side expiry function must be scheduled for reliable reassignment when the student and driver apps are not open.
- The existing project had no Admin portal or usable database schema for these requirements. This migration establishes a new schema; do not point the updated app at the old database.
- Run `flutter analyze` and `flutter test` locally after installing the Flutter SDK. This environment did not include the Flutter/Dart CLI, so a local build could not be verified here.

## Current prototype boundaries

- Driver requests arrive through Supabase Realtime while the driver app is active. Actual push notifications to a backgrounded/closed app still require Firebase Cloud Messaging (or another push provider) and device-token registration.
- Driver location refresh is foreground-based. Reliable background GPS tracking requires a dedicated background-location implementation and platform permissions.
- Admin analytics currently supports date-range filtering. Academic-year and semester presets should be mapped to CMDI's official academic calendar before those filters are added.
- The existing driver document-upload controls are still placeholders. The admin verification screen currently reviews the driver's saved vehicle/profile details, not uploaded OR/CR or license files.
- A Flutter SDK was not available in the editing environment. The project archive and source structure were checked, but `flutter analyze`, `flutter test`, and a device build still need to be run locally.


## Latest backend integration patch

- Emergency contacts now read/write `public.emergency_contacts` for the signed-in account. The driver SOS action uses the saved primary contact and still opens the SMS composer for user confirmation.
- Incident report form now inserts into `public.incident_reports` using the authenticated user ID and the database's allowed incident categories.
- Student trip history now loads the signed-in student's real `ride_requests`; the previous hardcoded sample rides were removed.
- Saved Places now uses `public.saved_places` with owner-only RLS. Apply migration `005_saved_places.sql` before opening that screen. Saved places currently store labels and addresses; map-pin coordinates/editing integration can be extended later.
- The support chat prototype's fabricated conversation and automatic staff reply were removed. The screen now clearly indicates that support chat is not connected instead of pretending a message was delivered.

The archive intentionally excludes generated Flutter build output. Run `flutter pub get`, `flutter analyze`, and a device build locally. This environment does not have the Flutter/Dart SDK, so compilation has not been verified here.
