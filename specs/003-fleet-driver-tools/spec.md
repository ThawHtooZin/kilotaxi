# Feature Specification: Fleet Driver Tools

**Feature Branch**: `003-fleet-driver-tools`

**Created**: 2026-12-20

**Status**: Revised

**Input**: Add the features identified in the taxi screenshot review across the driver app and fleet administration.

## User Scenarios & Testing

### User Story 1 - Configure and use fares (Priority: P1)

An admin sets city and outside-city rates and extra charges. A driver chooses the applicable rate before starting, sees the calculation and selects named extras.

**Why this priority**: Correct fares are essential to every trip.

**Independent Test**: Configure different rates, complete a trip in each mode and compare the saved breakdown with the selected rates.

**Acceptance Scenarios**

1. **Given** two configured modes, **When** a driver starts in either mode, **Then** the chosen rates remain fixed for that trip.
2. **Given** an enabled extra, **When** the driver adds or removes it, **Then** the total and breakdown change accordingly.

### User Story 2 - Review trips and earnings (Priority: P2)

A driver opens the menu, searches and filters history, reviews a route and sees earnings for a period.

**Why this priority**: Drivers need to reconcile their work.

**Independent Test**: Create completed and cancelled trips and filter by date and status.

**Acceptance Scenarios**

1. **Given** trips of both statuses, **When** a driver selects a status and date range, **Then** only matching trips and their totals appear.
2. **Given** a completed trip, **When** details open, **Then** its fare breakdown and recorded route are available.

### User Story 3 - Manage driver tools (Priority: P3)

A driver views their profile, language, pricing and notices. An admin manages announcements and records wallet adjustments and commissions. The driver menu does not include receipt or printer tools or a location settings page.

**Why this priority**: Fleet operations need clear communication and auditable balances.

**Independent Test**: Publish a notice and record a wallet adjustment, then view both as the affected driver.

**Acceptance Scenarios**

1. **Given** a published notice, **When** a driver opens the inbox, **Then** it is visible and can be marked read.
2. **Given** a wallet entry, **When** the driver opens wallet history, **Then** the amount, date and reason are visible.

### User Story 4 - Recognize the app and see the map (Priority: P1)

Drivers see consistent Kilo Taxi branding and can tell whether their current location and map are available.

**Independent Test**: Open the app with location permission and a working map connection, then repeat with map tiles unavailable.

**Acceptance Scenarios**

1. **Given** a working connection and location permission, **When** the meter opens, **Then** the map centers on the current location and shows nearby streets.
2. **Given** map tiles time out, **When** the meter is open, **Then** the driver sees a map connection message and can retry while GPS status remains visible.
3. **Given** the app or dashboard is opened, **When** branding is displayed, **Then** the same recognizable Kilo Taxi mark appears across surfaces.

### Edge Cases

- A rate changes during a trip. The original rate remains attached to the trip.
- A device is offline. Completed or cancelled trips remain in memory until uploaded. Closing the app before upload loses those records.
- A cancellation has no payable fare. It remains visible in history and is excluded from earnings.
- Repeated submissions must not duplicate wallet charges.
- Missing map tiles must leave GPS status and the recorded route available.
- Removing the location settings page must preserve location permission prompts and a way to recover from denied permission or disabled location services.

## Requirements

### Functional Requirements

- **FR-001**: Admins MUST configure city and outside-city distance rates, base fare and charge per waiting minute. Distance is charged from the first meter and final fares round up to 50 MMK.
- **FR-002**: Drivers MUST select an available pricing mode before starting a trip and see the active mode.
- **FR-003**: The system MUST preserve and verify the selected fare and extra charge prices for the entire trip.
- **FR-004**: Admins MUST manage named extra charges with recognizable icons and enabled status.
- **FR-005**: Drivers MUST be able to add and remove extras and see their amounts.
- **FR-006**: History MUST support all, completed and cancelled statuses, search, date ranges and totals.
- **FR-007**: Drivers MUST see their profile, vehicle, pricing and earnings from the driver interface. Receipt and printer tools MUST be removed from the driver interface.
- **FR-008**: Drivers MUST be able to choose English or Myanmar for the driver interface.
- **FR-009**: Admins MUST publish notices and set an optional minimum supported app version with a store link.
- **FR-010**: Drivers MUST see unread notices and an update message when their version is below the minimum.
- **FR-011**: Admins MUST record wallet credits and debits with a reason and configure a fixed commission per completed trip.
- **FR-012**: Drivers MUST see their balance and dated wallet entries. Completed trips MUST create at most one commission debit.
- **FR-013**: Admins MUST review trip statuses and routes, pricing, wallet entries and announcements.
- **FR-014**: Access to driver and admin records MUST be restricted to authorized accounts.
- **FR-015**: The meter MUST retain location status and actual recorded route independently of map tile availability.
- **FR-016**: The driver menu MUST omit the location settings page. Permission recovery MUST remain accessible from the meter when needed.
- **FR-017**: The mobile app icon, mobile branding, dashboard logo and dashboard favicon MUST use a consistent, recognizable Kilo Taxi identity that remains legible at small sizes.
- **FR-018**: The map MUST show street tiles at the current location when the configured provider is reachable, show a clear failure state with retry when tiles fail, and retain provider attribution.
- **FR-019**: Admins MUST be able to configure a supported map tile provider and its attribution. The selected provider and its usage terms must be confirmed before production rollout.
- **FR-020**: Every driver account MUST have one MMK wallet, including drivers with no transactions.
- **FR-021**: Trip history and recorded routes MUST be fetched from the API and MUST NOT be cached in device storage.
- **FR-022**: Active trips and pending uploads MUST remain in memory only. The app MUST retry uploads when connectivity returns while it remains running and warn the driver about pending uploads.
- **FR-023**: Existing locally stored pending trips MUST be moved into memory during the transition. Previously synced history MUST be removed from the device cache.

### Key Entities

- **Fare preset** represents rates for a pricing mode and its waiting rules.
- **Trip** records status, driver, selected rates, route and charges.
- **Extra charge** contains a name, icon, amount and enabled state.
- **Wallet entry** records a signed amount, reason, date and optional trip reference.
- **Announcement** contains a message, publication date and per-driver read state.
- **App version policy** contains the minimum supported version and store links.

## Success Criteria

### Measurable Outcomes

- **SC-001**: A driver can choose a fare mode and start a trip in three actions or fewer.
- **SC-002**: Every submitted fare matches the selected authorized rates and itemized charges.
- **SC-003**: History filters return only matching records and totals exclude cancellations.
- **SC-004**: Retrying a completed trip produces exactly one commission entry.
- **SC-005**: A published notice appears after the next successful refresh and can be marked read.
- **SC-006**: Receipt, printer and location settings entries are absent from the driver menu, and location permission recovery remains available.
- **SC-007**: A driver can distinguish a tile-loading failure from a GPS permission problem and retry the map without losing the trip.

## Assumptions

- Drivers select city or outside-city pricing manually before a trip. Automatic geographic boundaries are outside this scope.
- Commission is a configurable fixed MMK amount per completed trip, initially zero. Wallet entries are administrative accounting records and do not move real money.
- An insufficient wallet balance may go negative and does not prevent trips until the fleet defines a blocking policy.
- Notices are available on refresh. Push delivery and public driver registration are outside this scope.
- Existing records without a status are completed. Previously discarded cancellations cannot be restored.
- The requested location settings removal applies to the in-app page. The phone's permission controls remain necessary for GPS.
- The proposed logo direction is a simple taxi mark with a Kilo Taxi wordmark. Final visual approval is pending.
- The map provider and any budget for hosted tiles remain to be chosen. No provider can guarantee access from every mobile network.
- Only the local development SQLite database is refreshed. Production data is unaffected.
- Wallets belong to driver accounts. Administrators and customers do not receive wallets.
