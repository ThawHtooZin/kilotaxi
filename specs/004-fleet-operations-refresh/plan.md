# Implementation Plan: Fleet Operations Refresh

**Branch**: `004-fleet-operations-refresh` | **Date**: 2026-12-30 | **Spec**: [spec.md](spec.md)

**Input**: [Feature specification](spec.md)

## Summary

Extend the existing Flutter meter, Laravel API and React dashboard with per-preset OneDrop charges, required new-driver information, a combined profile, active-trip Live Map, inspectable charge markers and responsive dashboard layouts. Preserve existing records and completed trip history.

## Technical Context

**Language/Version**: Dart 3.9, PHP 8.3+, JavaScript/JSX and Android platform code
**Primary Dependencies**: Flutter, geolocator, Laravel 13, Sanctum, React, Vite and Leaflet
**Storage**: Existing Laravel database and protected profile photos, with a durable mobile queue for active-trip delivery
**Testing**: Existing Flutter and Laravel test suites, web lint/build and device/browser checks
**Target Platform**: Android and iOS driver app, responsive web admin, Linux API
**Project Type**: Mobile app, web dashboard and API
**Performance Goals**: Three-second active location and trail update target with connectivity
**Constraints**: Existing auth boundaries, nullable legacy driver fields, OS background restrictions, no new realtime infrastructure
**Scale/Scope**: Existing fleet and trip records, active-only polling with incremental route delivery

## Constitution Check

The repository constitution contains unfilled template placeholders and has no ratified project gates. Apply existing project conventions, preserve data compatibility and verify authenticated access and platform behavior. Recheck these decisions after design and before implementation.

## Project Structure

### Documentation

```text
specs/004-fleet-operations-refresh/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── contracts/fleet-api.md
├── quickstart.md
└── tasks.md
```

### Source Code

```text
api/
├── app/Models/
├── app/Http/Controllers/
├── app/Services/                  # new active-trip coordination as needed
├── database/migrations/
├── routes/api.php
└── tests/Feature/
mobile/
├── lib/data/models.dart
├── lib/meter/meter_controller.dart
├── lib/driver/{meter_page,tools_page,access_pages}.dart
├── lib/services/fleet_service.dart
├── lib/design/
├── android/app/src/main/
└── ios/Runner/
web/
├── src/pages/{Drivers,Fares,Overview}.jsx
├── src/components/{RouteMap,TripDetail,Layout}.jsx
├── src/lib/
└── src/index.css
```

**Structure Decision**: Extend the existing three applications. Use new migrations and models for active trips, samples and charge events as needed. Keep completed trips in the existing history flow. Add a Live Map page and shared map marker rendering in the web app.

## Design and Integration

1. Add nullable legacy-compatible driver fields, preset price and extra visibility with safe defaults. Enforce registration requirements in both clients and the API.
2. Capture a fare snapshot and stable charge IDs at Departure. Record each OneDrop independently and validate charges against the snapshot on the server.
3. Start an Android location foreground service while the app is visible, with an ongoing notification. Persist active-trip samples and events until acknowledged. Stop collection at trip end and reconcile the final trip idempotently.
4. Poll the authenticated live endpoints every three seconds while visible. Use incremental cursors for trails and full route retrieval on selection. Display stale data explicitly.
5. Render shared charge markers on live and saved routes. Group overlapping markers for inspection. Use a taxi fallback for unmatched car models.
6. Adapt layout and navigation for small screens while preserving desktop and Trip History behavior.

See [research.md](research.md), [data-model.md](data-model.md), [contracts/fleet-api.md](contracts/fleet-api.md) and [quickstart.md](quickstart.md).

## Complexity Tracking

The active-trip lifecycle adds server state because completed-trip-only submission cannot provide live monitoring. Incremental HTTP polling uses the existing API stack. No constitution violations are identified.
