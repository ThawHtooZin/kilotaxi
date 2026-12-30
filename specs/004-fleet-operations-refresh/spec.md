# Feature Specification: Fleet Operations Refresh

**Feature Branch**: `004-fleet-operations-refresh`
**Created**: 2026-12-30
**Status**: Draft
**Input**: Agreed Kilo Taxi feature TODOs covering the driver meter, OneDrop, driver profiles and registration, Live Map, route charge markers, and responsive administration.

## User Scenarios & Testing

### User Story 1 - Record a passenger drop during a trip (Priority: P1)

A driver marks each passenger drop with OneDrop. The meter continues running and adds the preset amount on every tap. Drivers can use Arrival and Departure to understand the trip states and see current waiting time prominently.

**Why this priority**: Drivers need to record real charges while driving with a clear meter.

**Independent Test**: Set a preset to 500 MMK per OneDrop, depart, tap three times and verify an additional 1,500 MMK in the trip total.

**Acceptance Scenarios**:

1. **Given** an active trip with a 500 MMK OneDrop price, **When** the driver taps OneDrop three times, **Then** three events and 1,500 MMK are added and the trip continues.
2. **Given** a different preset amount, **When** a driver departs with that preset, **Then** each tap uses that amount.
3. **Given** a trip is waiting, **When** the driver views the meter, **Then** current waiting time occupies the prominent metric position and total time remains visible in a smaller corner.
4. **Given** the meter actions, **When** the driver sees them, **Then** Start waiting is labeled Arrival, Get In is labeled Departure, and OneDrop replaces Cancel.

### User Story 2 - Register and view complete driver information (Priority: P1)

A driver or administrator enters the driver's address and car type during registration. The driver can view driver and vehicle information together in a Profile page under Driver Tools.

**Why this priority**: Fleet records must be usable for new registrations while existing records remain accessible.

**Independent Test**: Register through both mobile and dashboard with missing fields, then with valid fields; open the driver's profile and edit an existing incomplete record as an admin.

**Acceptance Scenarios**:

1. **Given** a new registration, **When** address or car type is missing or invalid, **Then** both forms and the API reject it with a field error.
2. **Given** a valid address, one of EV, Gas or Oil, a free-text Car Model and a separate License Number, **When** registration is submitted, **Then** the values are saved.
3. **Given** a legacy driver with no address or car type, **When** an admin opens the record, **Then** it loads and the admin can fill the fields.
4. **Given** a driver opens Driver Tools → Profile, **When** the page loads, **Then** the profile photo, driver details and vehicle details are grouped clearly.

### User Story 3 - Monitor active trips on Live Map (Priority: P2)

An authorized admin opens Live Map, finds a driver by name, follows the active trip and selects its trail to fit the whole recorded route.

**Why this priority**: Dispatchers can monitor ongoing journeys and identify stale tracking.

**Independent Test**: Depart on an Android device, move with connectivity, lock the screen, inspect updates in the dashboard, then end the trip.

**Acceptance Scenarios**:

1. **Given** a driver has not departed, **When** the map loads, **Then** no live marker or trail appears for that driver.
2. **Given** an active trip and working connectivity, **When** the driver moves, **Then** the location and growing trail update on a three-second cadence.
3. **Given** an active Android trip with required permissions, **When** the screen locks or the task is dismissed on a supported device, **Then** background tracking continues where the OS permits and a visible tracking notification is present.
4. **Given** updates stop, **When** the admin views the map, **Then** the last update time and stale state are visible.
5. **Given** a selected driver or trail, **When** the admin chooses the driver or clicks the trail, **Then** the map centers the driver or fits the full trail respectively.
6. **Given** a trip ends, **When** the next map update arrives, **Then** its live marker and trail disappear and its saved route remains available in Trip History.

### User Story 4 - Inspect charge locations on routes (Priority: P2)

An admin inspecting a saved trip or an active trail can see where each OneDrop or extra charge was applied.

**Why this priority**: Location-linked events make charges auditable.

**Independent Test**: Add two OneDrops and an extra during a trip, then inspect the live and saved route.

**Acceptance Scenarios**:

1. **Given** a charge with a valid GPS fix, **When** the route is shown, **Then** a small matching icon appears at its recorded coordinates.
2. **Given** a marker, **When** an admin hovers or taps it, **Then** its name, timestamp and latitude/longitude are available.
3. **Given** multiple taps at the same position, **When** the marker is inspected, **Then** each event remains accessible.
4. **Given** no reliable fix at the tap, **When** the event is reviewed, **Then** it is identified as having missing or stale location and no exact location is invented.

### User Story 5 - Use the dashboard on a phone or tablet (Priority: P2)

An administrator uses the dashboard on a phone, tablet or desktop with readable layouts and touch-friendly controls.

**Why this priority**: Overview currently wastes space on smaller screens.

**Independent Test**: Open Overview, Drivers, Trips, Fares and Live Map at phone, tablet and desktop widths.

**Acceptance Scenarios**:

1. **Given** a narrow screen, **When** Overview loads, **Then** sections use the available width and stat cards form two columns where space permits.
2. **Given** a touch device, **When** an admin navigates, filters or inspects a map, **Then** controls remain usable without page-level horizontal overflow.
3. **Given** a desktop, **When** the dashboard opens, **Then** the existing desktop and Trip History presentation remains usable.

### Edge Cases

- Repeated OneDrop taps must remain distinct; retries of the same submitted event must not duplicate a charge.
- An active preset changes while a trip is underway. Preserve the price captured at departure for that trip.
- Tracking loses connectivity or permission. Show the state, buffer available active-trip samples for later delivery and avoid claiming live coverage.
- Android force-stop, revoked permissions, device shutdown and vendor restrictions can interrupt tracking. Show the last received time and recover when the app can run again.
- Older trips and drivers may lack new fields or charge coordinates. Display an unavailable state without blocking access.
- Unknown car models use the default taxi icon. Several markers at the same position must remain inspectable.

## Requirements

### Functional Requirements

- **FR-001**: Admins MUST be able to set the OneDrop price per fare preset, initially 500 MMK.
- **FR-002**: Each OneDrop tap MUST add one charge without stopping the trip, using the trip's preset price.
- **FR-003**: The meter MUST use Arrival and Departure labels, replace Cancel with OneDrop, emphasize current waiting time and display total time in a smaller position.
- **FR-004**: Extras MUST use a dollar-sign icon in place of the plus icon and retain MMK currency labels. Icons MUST match their actions.
- **FR-005**: Driver registration in mobile, dashboard and API MUST require address and car type for new records. Existing database fields MUST remain nullable.
- **FR-006**: Car type MUST accept only EV, Gas or Oil. Car Model MUST accept free text and License Number MUST be a separate field. Relevant labels MUST replace Vehicle and Registration respectively.
- **FR-007**: Driver Tools MUST provide a Profile page combining driver and vehicle details and the profile photo.
- **FR-008**: Receipt and printer features, wallet history, driver-side fare settings and the separate location settings menu MUST be removed from driver navigation. Trip History, admin fare management and location permission handling MUST remain.
- **FR-009**: Admins MUST be able to show or hide each extra charge price in the driver view. Admins MUST retain individual charge details; the driver voucher MUST show only the extras total.
- **FR-010**: Live Map MUST show authorized admins only drivers with active departed trips and update both location and the growing trail every three seconds when samples and connectivity are available.
- **FR-011**: Android active-trip tracking MUST support screen lock and task dismissal where permitted, with visible tracking notification and permission handling. Tracking MUST stop at trip end.
- **FR-012**: Live Map MUST support driver selection to center the map and trail selection to fit the route. It MUST show stale update status and remove ended trips from the live view.
- **FR-013**: The map MUST use a top-down car icon when a matching asset is available and a default taxi icon otherwise.
- **FR-014**: OneDrop and extra charge events MUST record type, time and available GPS coordinates with location quality. Saved and live routes MUST display inspectable event markers.
- **FR-015**: Dashboard pages MUST adapt to phone and tablet widths, with fluid charts, readable sections and touch-friendly controls, while preserving desktop usability.
- **FR-016**: Live data and saved trip details MUST be accessible only to authorized users. Drivers MUST only submit tracking for their own active trip.

### Key Entities

- **Fare preset**: Existing fare configuration plus OneDrop price and per-extra price visibility.
- **Driver**: Identity, photo, address, car type, car model and license number.
- **Trip**: Driver, departure and end state, fare snapshot, totals and recorded route.
- **Charge event**: Unique tap, charge type, amount, time and optional GPS position and quality.
- **Live location sample**: Trip, timestamp, position, sequence and quality.

## Success Criteria

### Measurable Outcomes

- **SC-001**: Three OneDrop taps at 500 MMK produce exactly 1,500 MMK and three events.
- **SC-002**: Both registration interfaces and the API reject missing required new-driver fields and accept all three car types.
- **SC-003**: An active connected trip sends location and trail updates on the three-second schedule; ended trips disappear from Live Map on the next refresh.
- **SC-004**: Every charge with a valid fix is inspectable on the saved route and live route when active.
- **SC-005**: Overview, Drivers, Trips, Fares and Live Map can be used at phone, tablet and desktop widths without page-level horizontal overflow.
- **SC-006**: Existing drivers with null new fields remain viewable and editable.

## Assumptions

- OneDrop uses a price per preset, editable by admins, and is independent of other extras.
- Gas and Oil are the exact displayed choices alongside EV; no further fuel categories or make/model split are required.
- Price visibility is a display preference. A driver may infer amounts from totals; detailed admin data remains access-controlled.
- The requested three-second cadence is a target under operating-system and network constraints. Force-stop and power-off cannot guarantee continuous tracking.
- Car-specific artwork can be added as supplied; use the default taxi icon until a matching asset exists.
- No new receipt, printer, wallet history or driver fare settings screens are in scope.
