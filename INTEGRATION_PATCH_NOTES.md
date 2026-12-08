# ShareTrip integration patch notes

Based on the freshly reuploaded `sharetrip_work.zip`.

## Implemented in this patch
- Replaced the driver's device-only emergency contact with account-backed CRUD against `public.emergency_contacts`.
- Connected the driver's SOS SMS composer to the saved primary emergency contact. SMS remains user-confirmed; the app does not silently send messages.
- Connected the safety incident form to `public.incident_reports` with values matching the database CHECK constraint.
- Connected the student Privacy & Safety emergency-contact entry to the shared account-backed contacts screen and its report action to the incident form.
- Replaced hardcoded student trip-history records with the authenticated student's `ride_requests` data.
- Replaced hardcoded Saved Places with `public.saved_places` CRUD and added migration 005 with owner-only RLS.
- Removed the fake support chat welcome message and simulated staff auto-reply. The UI now truthfully says support chat is not connected.
- Added migration 004 to the repository for reproducibility. The hosted project already has this migration applied; do not rerun it unless needed (it is idempotent for existing tables/policies).

## Required action in the already-configured Supabase project
Run `supabase/migrations/005_saved_places.sql` in SQL Editor. Do not rerun migrations 001-004.

## Still outstanding
- Admin UI for reviewing incident reports and changing their status.
- A real support inbox/chat backend and admin support workflow.
- Saved-place map pin coordinates and integration with the ride booking picker.
- OTP registration/resend end-to-end verification.
- Tiered motorcycle fare support beyond the current single `per_km_rate` field.
- End-to-end device tests for student, driver, and admin flows.

## Validation
The Flutter/Dart SDK was not available in the patching environment. `flutter analyze`, `flutter test`, and Android/iOS builds must be run locally before treating this patch as build-verified.
