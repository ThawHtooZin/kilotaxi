# Kilo Taxi Mobile

Flutter app for Android and iOS. Customers see the fleet hotline. Drivers sign in with an admin-created phone number and password, start waiting, record a GPS trip at pickup and save the completed fare.

~~~sh
flutter pub get
flutter run --dart-define=API_BASE_URL=https://YOUR_API_HOST/api/v1
~~~

Debug and release builds connect to `https://kilotaxiapi.protechmm.com/api/v1` by
default. An explicit `API_BASE_URL` build-time define overrides the address.

## Development

- The driver sign-in screen contains only the phone number and password fields.
- Use HTTPS in production.
- The driver meter requests location permission when opened and centers on the latest GPS fix. Route recording begins at pickup. Screen-lock and background behavior depend on OS permissions and power management.
- Map tiles require internet. GPS capture and local trip storage can work without tiles. Review the [OpenStreetMap tile policy](https://operations.osmfoundation.org/policies/tiles/) before production deployment.
- Completed trips are stored in SQLite and queued for submission to the API. Sign in again as the same driver to sync pending trips.

See the [mobile specification](../specs/002-mobile-meter/spec.md) for the current flow and open fare decisions.
