# Research and Decisions

## Existing system

Laravel serves authenticated admin and driver APIs through Sanctum in `api/routes/api.php`. Fare presets and extra charges already exist, and completed trips are submitted with a client ID, fare authorization and route points. Flutter owns the meter and GPS streams in `mobile/lib/meter/meter_controller.dart`. React and Leaflet render saved routes in `web/src/components/RouteMap.jsx`. The current driver tools page exposes several sections that the new navigation will remove.

## Decisions

### Charge identity and price

Store a OneDrop price on each fare preset, initialized to 500 MMK for existing and new presets. Freeze the price and permitted extras in the trip authorization at departure. Record every tap as its own event with an idempotency key. Validate amounts against the authorized snapshot server-side. Preserve the current fare calculation and fixed rounding rules. The admin visibility toggle controls display only because totals can reveal prices.

### Location lifecycle

Start an active-trip record at Departure using the client trip UUID and existing fare authorization. Send ordered location samples and event markers in idempotent batches on a three-second target cadence. Keep a bounded durable queue during an active trip when offline, then flush in order. Stop collection locally on trip completion; retry the final status and remaining samples. Show the last received time and mark the trip stale after 15 seconds without an update. Persist only the data needed to finish and review trips.

Android location foreground services require appropriate permissions and a visible notification. Start the service while the driver is in the app at Departure. Screen lock and task dismissal should be tested on supported devices. Android can stop the app and its service, and force-stop, shutdown or manufacturer restrictions can interrupt tracking. Never promise uninterrupted tracking. See [Android foreground service types](https://developer.android.com/develop/background-work/services/fgs/service-types) and [user-initiated stopping](https://developer.android.com/develop/background-work/services/fgs/handle-user-stopping). Validate iOS background behavior separately using platform permissions and capabilities; do not imply Android guarantees apply to iOS.

### Live Map transport

Use authenticated polling at three-second intervals for active trip summaries and incremental samples. Keep a per-trip cursor so the map grows without downloading the full trail on every poll. Fetch the full active trail on selection and the saved route from the existing history endpoint after completion. Mark stale records and remove ended trips from the active response. This fits the existing HTTP stack and avoids adding a new service.

### Charge position

Capture the most recent acceptable GPS fix at the tap, including timestamp and accuracy. Use the existing GPS quality policy where applicable. Mark absent or stale fixes explicitly and do not draw them as precise markers. Identical positions may be grouped visually with a list of individual events.

### Registration and profile

Add nullable address and car type columns for legacy drivers. Require both in new mobile and admin forms and API validation. Keep model free text and license separate. Provide one read-only driver profile using the authenticated driver data and existing protected photo endpoint. Admins can edit existing records.

### Responsive layout

Use fluid page widths and breakpoint-based grids in the existing React layout. Prefer two compact stat columns on phones when readable and allow charts and maps to occupy the available width. Preserve the current desktop layout and Trip History behavior. Use touch-accessible marker details and navigation.

### Vehicle artwork

Use a model-to-asset lookup with case-insensitive matching and a default taxi icon. Ship the fallback now; add top-down images when supplied. Car Model remains free text.
