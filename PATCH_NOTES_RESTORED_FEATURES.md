# ShareTrip 2.0 – Restored Feature Patch

This patch is based on the current `sharetrip_work - Copy(1).zip` project. The old `sharetrip-user-master.zip` was used only as a feature reference.

## Restored in this patch
- Student and driver Messages tabs, using the prior Supabase conversations inbox screens.
- Driver pickup navigation screen with device GPS, map display, and external turn-by-turn directions handoff when pickup coordinates are provided.
- Driver Safety screen with emergency contact storage on the device, SOS SMS composer containing current coordinates, and 911 call shortcut.
- Safety incident report form UI.
- Driver dashboard shortcuts for pickup navigation and safety tools.
- Added direct `url_launcher` and `shared_preferences` dependencies and compatibility color aliases for restored messaging screens.

## Important limitations before backend work
- Messaging screens expect the `conversations` and related message tables/columns from the older schema. They will need to be reconciled with the current Supabase migration before messages can work end-to-end.
- Live student GPS sharing and in-app route refresh are not yet connected. The navigation screen shows the driver's real GPS and can hand off to Google Maps when pickup coordinates are supplied.
- Emergency contact is currently stored locally on the device. SOS opens the SMS composer; the driver must review and press Send.
- Safety report form is restored visually but does not persist or submit reports yet. Do not treat the Submit control as a working reporting channel until backend integration is completed.

## Apply
1. Back up the existing project folder.
2. Extract this archive into the existing project folder, preserving paths and allowing overwrite.
3. In PowerShell, run `flutter pub get`.
4. Restart the Flutter app (hot reload is not sufficient after dependency changes).

The archive excludes generated caches, local build output, `node_modules`, and machine-specific local configuration.
