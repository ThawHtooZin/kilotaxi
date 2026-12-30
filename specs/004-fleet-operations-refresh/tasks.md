# Tasks: Fleet Operations Refresh

**Input**: [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md), [data-model.md](data-model.md), [API contract](contracts/fleet-api.md)

**Organization**: Tasks are grouped by user story. Field references below point to the canonical definitions in [data-model.md](data-model.md). This is a planning document. Run implementation only when requested.

## Phase 1: Setup

- [X] T001 Review the existing meter, registration, fare authorization and trip routes in `api/routes/api.php`, `mobile/lib/meter/meter_controller.dart` and `web/src/components/RouteMap.jsx` against the API contract.
- [X] T002 [P] Inventory current responsive layouts and navigation in `web/src/components/Layout.jsx`, `web/src/pages/Overview.jsx` and `web/src/index.css`.
- [X] T003 [P] Review Android location permissions and existing GPS quality handling in `mobile/android/app/src/main/AndroidManifest.xml` and `mobile/lib/meter/gps_quality.dart`.

## Phase 2: Foundation

- [X] T004 Add a backward-compatible migration for the preset, extra visibility and driver fields defined in [data-model.md](data-model.md) `FarePreset.one_drop_mmk`, `ExtraChargePreset.show_price`, `Driver.address` and `Driver.car_type` in `api/database/migrations/`.
- [X] T005 [P] Extend `api/app/Models/FarePreset.php` and extra preset serialization for `FarePreset.one_drop_mmk` and `ExtraChargePreset.show_price` as defined in [data-model.md](data-model.md).
- [X] T006 [P] Extend `api/app/Models/Driver.php` for `Driver.address`, `Driver.car_type`, `Driver.vehicle_model` and `Driver.registration` from [data-model.md](data-model.md).
- [X] T007 Define migrations and models in `api/database/migrations/` and `api/app/Models/` for `ActiveTrip.client_id`, `ActiveTrip.driver_id`, `ActiveTrip.status`, `ActiveTrip.fare_snapshot`, `ActiveTrip.started_at`, `ActiveTrip.ended_at`, `LocationSample.sequence`, `LocationSample.recorded_at`, `LocationSample.latitude`, `LocationSample.longitude`, `LocationSample.accuracy_m` in [data-model.md](data-model.md).
- [X] T008 Create charge-event storage and model in `api/database/migrations/` and `api/app/Models/ChargeEvent.php` for `ChargeEvent.event_id`, `ChargeEvent.type`, `ChargeEvent.amount_mmk`, `ChargeEvent.occurred_at`, `ChargeEvent.latitude`, `ChargeEvent.longitude`, `ChargeEvent.fix_status`, `ChargeEvent.accuracy_m` from [data-model.md](data-model.md).
- [X] T009 Define shared mobile payload types and snapshot parsing in `mobile/lib/data/models.dart` using [data-model.md](data-model.md) and the API contract.

**Checkpoint**: Backward-compatible schema and shared payload shapes are ready for story work.

## Phase 3: User Story 1 - Record a passenger drop (P1)

**Goal**: Charge once per OneDrop tap and present clear meter actions.
**Independent Test**: Three taps at 500 MMK add 1,500 MMK without ending the trip.

- [X] T010 [US1] Extend fare and extra validation and admin responses in `api/app/Http/Controllers/AdminFleetController.php` for `FarePreset.one_drop_mmk` and `ExtraChargePreset.show_price` in [data-model.md](data-model.md).
- [X] T011 [US1] Add OneDrop price editing in `web/src/pages/Fares.jsx` and per-extra price visibility controls in the extra-charge editor in `web/src/pages/Fares.jsx`.
- [X] T012 [US1] Include authorized OneDrop and extra prices in fare snapshots and driver config in `api/app/Http/Controllers/DriverFleetController.php`.
- [X] T013 [US1] Implement idempotent charge validation and trip reconciliation in `api/app/Services/TripChargeService.php` and integrate with `api/app/Http/Controllers/DriverFleetController.php` using `ChargeEvent.event_id`, `ChargeEvent.type` and `ChargeEvent.amount_mmk` from [data-model.md](data-model.md).
- [X] T014 [US1] Add per-tap OneDrop events and captured pricing to `mobile/lib/meter/meter_controller.dart`; retain the existing trip after each tap.
- [X] T015 [US1] Update `mobile/lib/driver/meter_page.dart` and `mobile/lib/design/extra_icon.dart` with Arrival, Departure, OneDrop, prominent waiting time, smaller total time and a dollar-sign icon for Extras.
- [X] T016 [US1] Apply per-extra price visibility in `mobile/lib/driver/meter_page.dart` and show only the extras sum in the driver voucher in `mobile/lib/design/voucher_card.dart`.

**Checkpoint**: Repeated taps produce distinct charges and the driver can complete the trip.

## Phase 4: User Story 2 - Register and view driver information (P1)

**Goal**: Require address and car type for new drivers and provide a combined profile.
**Independent Test**: Submit incomplete and complete registrations in both interfaces, then edit a legacy driver.

- [X] T017 [US2] Require and validate `Driver.address`, `Driver.car_type`, `Driver.vehicle_model` and `Driver.registration` in `api/app/Http/Controllers/FleetAuthController.php` and admin creation in `api/app/Http/Controllers/AdminFleetController.php`; permit filling legacy records on update per [data-model.md](data-model.md).
- [X] T018 [P] [US2] Add mobile registration fields and validation in `mobile/lib/driver/access_pages.dart`.
- [X] T019 [P] [US2] Add dashboard registration and editing fields in `web/src/pages/Drivers.jsx`, with EV, Gas and Oil choices and free-text Car Model.
- [X] T020 [US2] Return combined profile data through `api/app/Http/Controllers/DriverFleetController.php` and parse it in `mobile/lib/services/fleet_service.dart`.
- [X] T021 [US2] Build a combined photo, driver and vehicle Profile in `mobile/lib/driver/tools_page.dart`; remove receipt/printer, wallet history, driver fare settings and separate location settings navigation while retaining Trip History and permission handling.
- [X] T022 [US2] Match tool icons to their labels in `mobile/lib/driver/tools_page.dart` and remove unused receipt/printer entry points in `mobile/lib/services/receipt_service.dart` and `mobile/lib/screens/settings_screen.dart` after checking references.
- [X] T023 [US2] Update driver directory and related labels in `web/src/pages/Drivers.jsx` and `mobile/lib/driver/access_pages.dart` to Car Model and License Number, preserving legacy values.

**Checkpoint**: New registrations validate on both clients and the API. Existing incomplete drivers remain editable.

## Phase 5: User Story 3 - Monitor active trips (P2)

**Goal**: Show active drivers and growing trails on Live Map.
**Independent Test**: Depart on Android, observe updates while moving and locked, select a trail, and end the trip.

- [X] T024 [US3] Implement active-trip start, sample ingestion and finish in `api/app/Http/Controllers/DriverActiveTripController.php` and `api/app/Services/ActiveTripService.php` with owner checks and idempotent reconciliation.
- [X] T025 [US3] Implement admin active summaries and cursor-based route retrieval in `api/app/Http/Controllers/AdminLiveTripController.php`, including last-received time and stale state.
- [X] T026 [US3] Register role-protected endpoints in `api/routes/api.php` following [contracts/fleet-api.md](contracts/fleet-api.md).
- [X] T027 [US3] Add durable active-trip sample and event delivery in `mobile/lib/services/active_trip_service.dart` using existing storage and the API contract.
- [X] T028 [US3] Connect Departure, three-second sample delivery, offline retry and trip completion in `mobile/lib/meter/meter_controller.dart`; stop location collection on end.
- [X] T029 [US3] Configure Android location foreground service and notification in `mobile/android/app/src/main/AndroidManifest.xml` and `mobile/android/app/src/main/kotlin/`; connect lifecycle and permission handling to Flutter.
- [X] T030 [US3] Review iOS active-trip location capabilities and permissions in `mobile/ios/Runner/Info.plist` and `mobile/ios/Runner/Runner.entitlements`; handle unavailable background tracking visibly.
- [X] T031 [P] [US3] Build Live Map polling and incremental trail state in `web/src/lib/liveMap.js` and a driver selector and map view in `web/src/pages/LiveMap.jsx`.
- [X] T032 [US3] Add Live Map navigation and route in `web/src/components/Layout.jsx` and `web/src/App.jsx`; remove ended trips on refresh.
- [X] T033 [US3] Implement model-based top-down icon lookup and default taxi fallback in `web/src/lib/vehicleIcons.js` and `web/public/`, following `VehicleIcon.model_key` and `VehicleIcon.asset` in [data-model.md](data-model.md).
- [X] T034 [US3] Add driver centering and full-trail fit on selection to `web/src/pages/LiveMap.jsx`.

**Checkpoint**: Active trips update while connected, stale trips are identifiable, and ended trips leave Live Map.

## Phase 6: User Story 4 - Inspect charge locations (P2)

**Goal**: Show individual charge positions on live and saved routes.
**Independent Test**: Record repeated OneDrop and extra taps, then inspect their markers and missing-fix states.

- [X] T035 [US4] Capture GPS quality and tap time in `mobile/lib/meter/meter_controller.dart` using `ChargeEvent.occurred_at`, `ChargeEvent.latitude`, `ChargeEvent.longitude`, `ChargeEvent.fix_status` and `ChargeEvent.accuracy_m` from [data-model.md](data-model.md).
- [X] T036 [US4] Return stored charge events in `api/app/Http/Controllers/TripRouteController.php` and the live route controller; preserve empty results for legacy trips.
- [X] T037 [US4] Render charge-specific icons, hover/tap details and overlapping event lists in `web/src/components/RouteMap.jsx`.
- [X] T038 [US4] Wire event markers into saved route detail in `web/src/components/TripDetail.jsx` and active trails in `web/src/pages/LiveMap.jsx`.

**Checkpoint**: Every valid fix is inspectable and missing fixes are identified without fabricated coordinates.

## Phase 7: User Story 5 - Responsive dashboard (P2)

**Goal**: Make the dashboard usable on phones and tablets while preserving desktop layouts.
**Independent Test**: Review Overview, Drivers, Trips, Fares and Live Map at phone, tablet and desktop widths.

- [X] T039 [P] [US5] Make Overview cards, charts and sections fluid in `web/src/pages/Overview.jsx` and `web/src/index.css`.
- [X] T040 [US5] Adapt navigation, page widths and touch controls in `web/src/components/Layout.jsx` and `web/src/components/Modal.jsx`.
- [X] T041 [US5] Adapt driver, fare and trip tables and filters in `web/src/pages/Drivers.jsx`, `web/src/pages/Fares.jsx`, `web/src/pages/Trips.jsx` and `web/src/components/TripTable.jsx`.
- [X] T042 [US5] Make map controls and marker details touch accessible in `web/src/components/RouteMap.jsx` and `web/src/pages/LiveMap.jsx` without changing desktop Trip History behavior.

**Checkpoint**: The dashboard has no page-level horizontal overflow at the target widths.

## Phase 8: Polish and Validation

- [X] T043 Review authorization and replay handling in `api/app/Services/ActiveTripService.php` and `api/app/Services/TripChargeService.php`, including cross-driver access and conflicting retries.
- [X] T044 Run existing API and Flutter checks from `api/` and `mobile/`, and web lint/build from `web/`. Resolve regressions in the affected files.
- [ ] T045 Follow [quickstart.md](quickstart.md) on a supported Android device and responsive browser sizes; record background restrictions and any remaining gaps.

## Dependencies and Execution Order

- Setup precedes foundation. Foundation precedes all stories.
- US1 and US2 can proceed independently after foundation, with coordination where they edit shared controllers or UI files.
- US3 needs the shared trip and charge types. US4 needs US1 charge events and US3 live route delivery for live markers.
- US5 can start after foundation. Its final map checks depend on US3 and US4.
- Polish follows the selected stories.

### Parallel Opportunities

- T002 and T003 can run alongside T001.
- T005 and T006 can run in parallel after the migration design is agreed.
- T018 and T019 can run in parallel once the registration contract is settled.
- T031 can start with the agreed live API contract while backend work proceeds.
- T039 can run alongside backend or mobile work.

## Implementation Strategy

1. Complete setup and foundation.
2. Deliver US1 and US2 as the first usable increment.
3. Deliver US3 and US4 together for live and historical route inspection.
4. Complete US5 and run the validation guide before release.

## Notes

- `[P]` marks work on separate files that can proceed when its prerequisites are met.
- No production data reset is part of this feature.
- Use the default taxi image until the user supplies additional car artwork.
