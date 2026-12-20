# Local Setup and Review

## Run

Follow the [workspace setup](../../README.md) to start the API, dashboard and phone app. Create an administrator with `php artisan fleet:admin` in `api/`.

## Walkthrough

1. Sign in to the dashboard, set the hotline and create a driver.
2. Copy the device credential and pair the phone under Settings → Fleet connection.
3. Start and finish a trip. Review its local receipt and the submitted trip in the dashboard.
4. Open the passenger screen and use the phone number to open the dialer.
5. Complete a trip offline. Reconnect and use Sync trips to retry pending submissions.

## Behavior and limits

- Fare values are sample defaults. Confirm local pricing rules and any applicable taxi regulations before commercial use. Waiting time is charged only while a recent valid speed is below the configured threshold. The total applies the minimum, then rounds up to the configured increment.
- Location accuracy, foreground services and background execution depend on device permissions, battery settings and operating system restrictions. A recovered trip opens paused until the driver resumes it.
- OpenStreetMap tiles require a connection and are attributed in the map. Missing tiles do not stop GPS or fare calculation.
- Bluetooth printing requires a compatible BLE device with the correct write characteristic and service UUID. Printer commands and character support vary by model.
- Fleet submissions contain totals and the fare snapshot. Coordinates stay local. Trips started before pairing and trips restored from backups are not uploaded automatically.
- The passenger screen uses the last cached hotline. It displays an unconfigured message until an administrator sets one.
- Admin preview data is labeled and is replaced by server data after sign in. An empty fleet shows no submitted trips.
- Support contact is configurable on the phone. Final company terms must be supplied before publishing. Device background behavior and printer compatibility require physical device checks.
