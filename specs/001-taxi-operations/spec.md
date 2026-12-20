# Feature Specification: Kilo Taxi Operations

**Feature** 001-taxi-operations  
**Created** 2026-12-20  
**Status** Implemented; device checks pending

## User Scenarios

### US1 — Operate a taxi meter (P1)

A driver starts a trip on a phone, sees the fare and journey information update, pauses when needed, adds charges, and finishes or cancels the trip. The driver can continue without an internet connection.

**Independent acceptance** Starting a trip with a saved fare configuration shows one active trip. Valid movement updates distance and fare. Waiting below the configured speed threshold adds waiting time. Pausing stops charges, resuming restarts them, and finishing shows the final breakdown. Cancelling asks for confirmation and does not save a completed trip. Reopening after a crash restores the active trip from local storage.

### US2 — Review journeys and earnings (P1)

A driver opens history, filters by date, reviews a trip and its route, shares or prints a receipt, and checks earnings for a day, week, month or custom period.

**Independent acceptance** Saved trips appear in history and their totals contribute to the selected period. Details retain the original fare rules. Deleting a trip requires confirmation and removes it from local earnings. An unavailable map does not prevent reading the trip.

### US3 — Configure the meter (P1)

A driver saves profile and vehicle details, chooses or edits fare presets, changes language and appearance, controls sound and wake lock, and backs up or restores local records. The driver can configure receipt text and a compatible Bluetooth printer and print a sample.

**Independent acceptance** Saved settings survive reopening. A new trip uses the selected preset while earlier trips retain their original rules. A backup can restore records after validation. English and Myanmar preferences change the visible core navigation and meter labels.

### US4 — Manage the fleet (P1)

An administrator signs in to a React dashboard, sees fleet totals and recent completed trips, manages driver records and fare presets, and updates the taxi hotline. The dashboard follows the Dhamma School reference with a dark sidebar, paper background, green accents, compact cards and clear tables.

**Independent acceptance** An authorized administrator can create a driver and issue a device credential, edit or disable a driver, edit fare presets and save the hotline. Only submitted trips appear in fleet totals. Search and navigation lead to the relevant records. An unauthenticated visitor cannot access fleet data.

### US5 — Share completed totals with the fleet (P2)

A paired driver can send completed trip totals when connected. Local trip operation continues while offline. The administrator sees submitted totals and driver information.

**Independent acceptance** A driver pairs using a credential issued by an administrator. A completed trip can be submitted once or retried without duplicate records. Another driver's credential cannot submit or read that driver's records. Failed submissions remain available for retry.

### US6 — Show the passenger hotline (P2)

A passenger opens the passenger screen on the phone and sees the taxi hotline number on a simple blank screen.

**Independent acceptance** The screen displays the configured hotline prominently and can open the phone dialer. The last saved number remains visible offline. When no number is configured, the screen says so without displaying a made up number.

## Edge Cases

- Reject inaccurate or stale GPS fixes and implausible jumps. Show GPS status while keeping the last valid totals.
- Prevent two simultaneous trips. Restore a saved active trip in a paused state after a crash until the driver resumes it.
- Stop counting paused time and distance. Handle clock changes without negative durations.
- Preserve completed records if a network request or map tile fails.
- Reject malformed backups before changing local records. Keep a copy of existing records when importing.
- Handle denied location or Bluetooth permissions with an explanation and a way to open settings.
- Show an empty dashboard or history when there is no data. Avoid presenting sample data as real fleet activity.
- Disabling or replacing a driver credential blocks later submissions using that credential.

## Requirements

### Functional Requirements

- FR-001 The mobile meter MUST support start, pause, resume, finish, cancel, extra charges, current speed, distance, elapsed time, waiting time, GPS status and live MMK fare.
- FR-002 The meter MUST calculate fares independently of the screen and persist active state and valid route points locally.
- FR-003 The fare MUST include the base fare, distance beyond the included distance, waiting charges and extras. Apply the minimum and then round up to the configured increment. Preserve the fare rules used for each trip.
- FR-004 Waiting MUST accumulate while valid speed readings are below the configured threshold during an active trip. A missing GPS fix MUST NOT be treated as proof of waiting.
- FR-005 Trip summaries and details MUST show times, distance, duration, fare breakdown and a route when available. The map MUST show live position, route, start and end markers, zoom and recenter.
- FR-006 History MUST support date filtering, search, details, confirmed deletion, receipt sharing and compatible Bluetooth printing.
- FR-007 Earnings MUST show total revenue, trips, distance, duration and a chart for daily, weekly, monthly and custom periods.
- FR-008 Settings MUST support driver and vehicle details, taxi group, fare presets, receipt header and footer, printer setup, Myanmar and English, light and dark appearance, sound, wake lock and backup export and restore.
- FR-009 Admin access MUST require authentication. The dashboard MUST show revenue, completed trips, drivers with submitted trips in the selected period, distance, recent trips and a daily revenue chart.
- FR-010 Admin MUST be able to create and edit drivers and vehicles, disable credentials, issue replacement credentials, manage fare presets and update the hotline.
- FR-011 The mobile app MUST allow pairing to the fleet, fetching settings and submitting completed trip totals with stable identifiers. Submission MUST be idempotent. GPS coordinates remain on the device.
- FR-012 The passenger screen MUST show the taxi hotline, use the cached number offline and offer the phone dialer.
- FR-013 The meter MUST continue in the background where platform permissions allow and recover persisted state on launch. It MUST remain usable without a fleet connection.

### Key Entities

- Driver and Vehicle identify a driver and vehicle and may be provisioned by an administrator.
- Trip stores a stable identifier, driver, times, distance, duration, waiting, fare breakdown, extras and a snapshot of its pricing.
- TripLocation stores the local sequence of accepted coordinates and timestamps.
- FareConfiguration stores base fare, included distance, distance rate, waiting rate and threshold, minimum and rounding.
- AppSettings stores local preferences and receipt settings. Fleet settings store the public hotline.
- Administrator owns access to the management dashboard. A device credential identifies a single driver.

## Success Criteria

- SC-001 A driver can finish and retrieve a trip with the phone offline.
- SC-002 A resumed trip uses its original fare rules and contains no duplicated active record.
- SC-003 A repeated submission produces exactly one fleet record per trip identifier.
- SC-004 An administrator can reach each management area from the sidebar and see totals consistent with submitted records.
- SC-005 A passenger can read the saved hotline in one screen and open the dialer with one tap.

## Assumptions and Scope

The mobile app offers a driver area and a simple passenger screen. The passenger screen has no booking, dispatch or payment flow. Fleet sharing is available to paired drivers and only sends completed totals. The hotline is set by an administrator. Exact fare rules and any local regulatory requirements should be reviewed before live commercial use. Bluetooth printing requires a compatible printer and its service and characteristic identifiers. Map tiles require connectivity. GPS calculations and local storage work without tiles.
