# Fleet API

All paths are under /api/v1. Requests and responses use JSON. Protected routes require a Bearer token. Validation errors return 422, invalid credentials 401 and unauthorized roles 403.

## Public

- GET /contact returns the configured hotline.
- POST /admin/login accepts email and password and returns an admin token and user name. Rate limited.

## Administrator

- POST /admin/logout revokes the current token.
- GET /admin/overview?period=7 or 30 returns totals, daily revenue and recent trips.
- GET /admin/drivers?search= lists drivers.
- POST /admin/drivers creates a driver and returns the device credential once.
- PATCH /admin/drivers/{id} updates driver and vehicle details or enabled state.
- POST /admin/drivers/{id}/credential replaces the credential and returns it once.
- GET /admin/trips?search=&page= returns paginated submitted trips.
- GET and POST /admin/fares list and create presets.
- PATCH /admin/fares/{id} updates a preset.
- GET and PATCH /admin/settings read and update the hotline and default preset.

## Driver

- GET /driver/config returns the driver, available presets and hotline.
- POST /driver/trips accepts client_id, started_at, ended_at, distance_m, active_seconds, waiting_seconds, total_mmk, breakdown, extras and fare_snapshot. Returns the stored trip. Repeating an identical submission succeeds without duplication. Conflicting content returns 409.

Only authenticated admins may access admin routes. Only enabled drivers may access driver routes. Dates are ISO 8601 UTC and money is expressed in whole MMK.
