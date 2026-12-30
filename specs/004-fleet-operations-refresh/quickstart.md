# Validation Guide

Run these checks after implementation in a development environment. Do not reset production data.

1. Start the Laravel API with a development database, the React dashboard and a Flutter device build using the project's normal setup.
2. Set a fare preset's OneDrop price to 500 MMK. Depart, tap three times, and verify 1,500 MMK in extras and three distinct events. Change the preset and verify the active trip keeps its captured price.
3. Toggle visibility for one extra. Check the driver screen and voucher, then verify the admin can still inspect the individual charge.
4. Register through mobile and dashboard with missing address or car type. Confirm validation, then register EV, Gas and Oil examples with free-text models. Open an existing incomplete driver and fill the fields.
5. Open Profile under Driver Tools. Check the photo and combined details, navigation removals, and continued Trip History and admin fare management.
6. On Android, depart with location permission, move, lock the screen and dismiss the task on a supported device. Verify notification, location and trail updates in Live Map. Test permission revocation, offline recovery and force-stop separately.
7. Select a driver, click the trail to fit it, and tap or hover charge icons. Check names, timestamps and coordinates. Test repeated taps and unavailable GPS.
8. End the trip. Verify the marker and trail disappear from Live Map after refresh and the route remains in Trip History.
9. Review Overview, Drivers, Trips, Fares and Live Map on phone, tablet and desktop widths. Check touch navigation, charts, map interactions and absence of page-level horizontal overflow.

## Local commands

Use an existing development environment and database. Apply migrations only to that development database.

```sh
cd api
php artisan migrate
php artisan test
php artisan serve
```

In another terminal, from the repository root

```sh
cd web
npm run lint
npm run build
npm run dev
```

For a connected Android device, from the repository root

```sh
cd mobile
flutter analyze
flutter test
flutter devices
flutter run --dart-define=API_BASE_URL=https://YOUR_DEV_API_HOST/api/v1
```

Use a reachable development API URL and sign in with development accounts. The automated checks cover existing suites. The device and browser steps above verify the new behavior and platform restrictions.

## Validation results

- API suite passed with 24 tests and 185 assertions, including repeated OneDrop events, conflicting replays and driver ownership.
- Flutter analysis and 10 tests passed.
- Web lint and production build passed. Browser checks covered Overview, Drivers, Trips, Fares and Live Map at 390, 768 and 1440 pixels with no page-level horizontal overflow. A seeded live charge marker displayed its name, time and coordinates.
- Android release Kotlin compilation and the full Flutter release APK build passed (54.1 MB). No Android device was connected, so screen-lock, task dismissal, permission revocation and real-world GPS behavior still require device validation.
- Android force-stop, device shutdown and vendor power management can interrupt tracking. The dashboard displays the last received update and marks stale trips.
