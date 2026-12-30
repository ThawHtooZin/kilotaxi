# Fleet API Contract

Proposed additions to `/api/v1`. Reuse existing authentication, role middleware and JSON validation errors. All amounts are integer MMK. Fields and bounds are defined in [data-model.md](../data-model.md).

## Existing resources

- Admin fare create/update and list include `one_drop_mmk`.
- Admin extra charge create/update and list include `show_price`. Driver config includes display visibility and authorized pricing information required by the meter.
- Driver registration and admin driver create require `address`, `car_type`, `vehicle_model` and `registration`. Existing driver responses may return null for new fields.
- Admin driver update supports filling legacy fields. Driver config returns profile details and the protected photo remains available through the existing photo endpoint.
- Admin trip detail and route responses include charge events and their location quality. Older trips return an empty event list when unavailable. Driver voucher receives only the extras total.

## Active trip lifecycle

| Method and path | Role | Behavior |
| --- | --- | --- |
| POST /driver/active-trips | Driver | Start or recover the caller's trip with client ID, departure time and fare authorization. Return the same record for a matching retry. |
| POST /driver/active-trips/{clientId}/samples | Driver | Submit ordered samples and charge events in a bounded batch. Reject another driver's trip. Deduplicate by sequence and event ID. |
| POST /driver/active-trips/{clientId}/finish | Driver | Reconcile the final samples, events and fare with existing trip submission. Mark ended once and return the saved trip ID. |
| GET /admin/live-trips | Admin | Return active trips with driver, car model, last position, last received time and stale status. |
| GET /admin/live-trips/{activeTrip}/route | Admin | Return active route samples and charge events after an optional sequence cursor. Support a full initial route fetch. |

Use the driver identity with client ID for driver requests to avoid collisions. Admin route requests use the server active-trip ID. Validate coordinates, event types and snapshot prices. Return 401/403 for missing or insufficient authorization, 404 for inaccessible records, 422 for invalid payloads and 409 for conflicting reuse of an idempotency key. Reject new samples after completion except an idempotent retry of the accepted final submission.

## Client behavior

Poll only while the Live Map is visible. A missing update marks a trip stale after 15 seconds without a received update. Ended trips disappear on the next successful refresh. Offline delivery preserves tap identity and sequence. Do not invent coordinates for events with missing or stale fixes.
