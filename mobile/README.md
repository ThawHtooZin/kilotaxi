# Kilo Taxi Mobile

Flutter app for Android and iOS. Customers see the fleet hotline. Drivers sign in with an admin-created phone number and password, start waiting, record a GPS trip at pickup and save the completed fare.

~~~sh
flutter pub get
flutter run --dart-define=API_BASE_URL=https://YOUR_API_HOST/api/v1
~~~

Release builds connect to `https://kilotaxiapi.protechmm.com/api/v1` by default.
Run `flutter run --release` without a define to use that address. An explicit
`API_BASE_URL` define overrides the default. Debug builds retain the local
development address and the development server setting.

## Development

- The debug sign-in screen includes **Preview meter design**. Preview data is stored separately and never sent to the fleet.
- For a physical iPhone, run Laravel on the Mac with `php artisan serve --host=0.0.0.0 --port=8000` from `api/`. Connect both devices to the same network and use the Mac’s LAN address. `127.0.0.1` on the phone refers to the phone itself.
- On the debug driver sign-in screen, open **Development server**, enter the full address such as `http://192.168.100.178:8000/api/v1`, then select **Save and test connection**. Allow Kilo Taxi’s Local Network permission in iOS Settings if prompted.
- Alternatively, pass the address when starting Flutter, for example `flutter run --dart-define=API_BASE_URL=http://192.168.100.178:8000/api/v1`. Replace the example IP with the Mac’s current Wi-Fi IP. A supplied define takes precedence on app startup.
- Use HTTPS in production.
- Grant location permission at pickup. Screen-lock and background behavior depend on OS permissions and power management.
- Map tiles require internet. GPS capture and local trip storage can work without tiles. Review the [OpenStreetMap tile policy](https://operations.osmfoundation.org/policies/tiles/) before production deployment.
- Completed trips are stored in SQLite and queued for submission to the API. Sign in again as the same driver to sync pending trips.

See the [mobile specification](../specs/002-mobile-meter/spec.md) for the current flow and open fare decisions.
