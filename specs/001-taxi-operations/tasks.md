# Tasks — Kilo Taxi Operations

**Input** [Specification](spec.md), [Plan](plan.md), [Data model](data-model.md), [API](contracts/api.md)

## Phase 1 — Setup

- [x] T001 Confirm the existing React, Laravel and Flutter projects in web/, api/ and mobile/.
- [x] T002 Add Tailwind and icons to web/package.json and web/vite.config.js.
- [x] T003 Add location, maps, storage, sharing and printer dependencies to mobile/pubspec.yaml.
- [x] T004 Configure location and Bluetooth permissions in mobile/android/app/src/main/AndroidManifest.xml and mobile/ios/Runner/Info.plist.

## Phase 2 — Foundation

- [x] T005 Create fleet schema and models in api/database/migrations/ and api/app/Models/.
- [x] T006 Implement admin creation and scoped access in api/app/Console/Commands/ and api/app/Http/Middleware/.
- [x] T007 Implement fleet routes and validation in api/routes/api.php and api/app/Http/Controllers/.
- [x] T008 Create the web API client and session handling in web/src/lib/.
- [x] T009 Create the local SQLite store and data types in mobile/lib/data/.
- [x] T010 Implement fare arithmetic and recoverable meter state in mobile/lib/meter/.

## Phase 3 — US1 — Operate the meter

- [x] T011 [US1] Connect location updates, foreground service and trip recovery in mobile/lib/services/ and mobile/lib/meter/.
- [x] T012 [US1] Build meter controls, fare display and route map in mobile/lib/screens/meter_screen.dart.
- [x] T013 [US1] Build trip summary, extras and confirmation flows in mobile/lib/screens/trip_screen.dart.

## Phase 4 — US2 — Review journeys

- [x] T014 [US2] Build history search, date filters, trip details and deletion in mobile/lib/screens/history_screen.dart.
- [x] T015 [US2] Build period totals and earnings chart in mobile/lib/screens/earnings_screen.dart.
- [x] T016 [US2] Add receipt sharing and compatible BLE printing in mobile/lib/services/receipt_service.dart.

## Phase 5 — US3 — Configure the meter

- [x] T017 [US3] Build fare presets and profile settings in mobile/lib/screens/settings_screen.dart.
- [x] T018 [US3] Add language, appearance, wake lock, sound and receipt settings in mobile/lib/screens/ and mobile/lib/services/.
- [x] T019 [US3] Add validated backup export and restore in mobile/lib/services/backup_service.dart.
- [x] T020 [US3] Add printer scanning, configuration and test printing in mobile/lib/services/receipt_service.dart and mobile/lib/screens/settings_screen.dart.

## Phase 6 — US4 — Manage the fleet

- [x] T021 [US4] Implement admin login, overview aggregates and management endpoints in api/app/Http/Controllers/.
- [x] T022 [US4] Implement driver credentials, fare presets and hotline persistence in api/app/Http/Controllers/ and api/app/Models/.
- [x] T023 [US4] Build responsive navigation, top bar and sign in in web/src/components/ and web/src/App.jsx.
- [x] T024 [US4] Build the dashboard cards, revenue chart and recent trips table in web/src/pages/Overview.jsx.
- [x] T025 [US4] Build driver, trip, fare and hotline management pages in web/src/pages/.
- [x] T026 [US4] Apply the Dhamma School inspired palette and responsive styles in web/src/index.css.

## Phase 7 — US5 — Share completed totals

- [x] T027 [US5] Implement driver configuration and idempotent trip submission in api/app/Http/Controllers/.
- [x] T028 [US5] Add secure pairing, settings refresh and retry of pending trips in mobile/lib/services/fleet_service.dart.
- [x] T029 [US5] Connect local completed trips to the submission queue in mobile/lib/meter/ and mobile/lib/data/.

## Phase 8 — US6 — Show the hotline

- [x] T030 [US6] Add public hotline access and local cache in api/routes/api.php and mobile/lib/services/fleet_service.dart.
- [x] T031 [US6] Build the minimal passenger screen and dialer action in mobile/lib/screens/passenger_screen.dart.
- [x] T032 [US6] Connect mobile navigation, passenger access and settings in mobile/lib/main.dart.

## Phase 9 — Completion

- [x] T033 Update setup and operation instructions in README.md and the project readmes.
- [x] T034 Review implemented behavior against the specification and record platform limitations in specs/001-taxi-operations/quickstart.md.

## Dependencies

Complete setup and foundation before the stories. US1 provides the local trip lifecycle used by US2 and US5. US3 uses the shared settings store. US4 provides the credentials and settings used by US5 and US6. The passenger screen can work with a cached hotline independently of trip tracking.

## Parallel work

After the foundation, the web pages and mobile screens can be developed independently when their shared interfaces are stable. The history and earnings views can use the same stored trip records.

## Delivery order

Start with the local meter, then add records and settings. Add fleet administration and optional sharing, then the passenger hotline screen.
