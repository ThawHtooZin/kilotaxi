# Data Model

Existing records retain their current fields unless described below. Names are proposed wire/storage names and should be kept consistent across API and clients.

## FarePreset

- `FarePreset.one_drop_mmk` is a nonnegative integer in MMK, default 500.
- The trip captures the preset price at Departure so later edits do not change prior charges.

## ExtraChargePreset

- `ExtraChargePreset.show_price` is a boolean, default true for existing records.
- Admins can read and change it. Driver displays respect it per charge; admin details retain amounts.

## Driver

- `Driver.address` is a nullable string of at most 255 characters for legacy records, required and nonblank for new registration.
- `Driver.car_type` is nullable for legacy records and required on new registration, with values EV, Gas or Oil.
- `Driver.vehicle_model` is nonblank free text up to 255 characters for new registration.
- `Driver.registration` is the separate nonblank License Number, up to 100 characters for new registration. Preserve existing values.

## ActiveTrip

- `ActiveTrip.client_id` is a UUID unique per driver, reused for retries.
- `ActiveTrip.driver_id` identifies the authenticated owner.
- `ActiveTrip.status` is active or ended. Only active trips appear on Live Map.
- `ActiveTrip.fare_snapshot` holds the authorized preset rates and allowed charge prices captured at Departure.
- `ActiveTrip.started_at` and `ActiveTrip.ended_at` are UTC timestamps, with end nullable while active.
- On completion, reconcile with the existing Trip by client ID and retain its route and charge events for history.

## ChargeEvent

- `ChargeEvent.event_id` is a UUID unique within a trip. Retrying it must not add a second charge.
- `ChargeEvent.type` is OneDrop or an authorized extra charge identifier.
- `ChargeEvent.amount_mmk` is a nonnegative integer derived from the trip snapshot.
- `ChargeEvent.occurred_at` is the UTC tap timestamp.
- `ChargeEvent.latitude` and `ChargeEvent.longitude` are nullable together, within geographic bounds of -90 to 90 and -180 to 180 respectively.
- `ChargeEvent.fix_status` is valid, stale or missing. Only valid fixes are plotted as precise markers.
- `ChargeEvent.accuracy_m` is nullable and nonnegative. Retain the fix timestamp when available.

## LocationSample

- `LocationSample.sequence` is a nonnegative integer unique within an active trip.
- `LocationSample.recorded_at` is a UTC timestamp.
- `LocationSample.latitude` and `LocationSample.longitude` are within geographic bounds of -90 to 90 and -180 to 180 respectively.
- `LocationSample.accuracy_m` is nullable and nonnegative.
- Samples belong to an active trip and are accepted only from its owner. Idempotent retries may fill previously missing sequences.

## VehicleIcon

- `VehicleIcon.model_key` is a normalized lookup key derived from free-text Car Model.
- `VehicleIcon.asset` points to an available top-down image or the bundled default taxi icon.
