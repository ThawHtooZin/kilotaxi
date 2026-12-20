# Kilo Taxi API

Laravel API using SQLite and Sanctum tokens. See the [workspace setup](../README.md#api) and [current mobile specification](../specs/002-mobile-meter/spec.md).

~~~sh
composer install
cp .env.example .env
php artisan key:generate
touch database/database.sqlite
php artisan migrate
php artisan fleet:admin
php artisan serve
~~~

Copy `.env.example` and generate the application key only for a fresh installation. The admin command prompts for a password of at least 12 characters. Migrations create the initial fare preset and an empty hotline.

`GET /api/v1/contact` is public. Drivers sign in with `POST /api/v1/driver/login` using a phone number and password. Admin and driver routes use scoped bearer tokens. Admins manage driver accounts, fares, extra charges and the hotline. The server verifies submitted fares against the driver-specific authorization issued with the fare configuration.

For local phone access, bind the development server to a reachable interface. Use HTTPS and a production server for deployment. Keep the application key stable while phones may have unsynced trips.

## Production deployment

The production site is https://kilotaxiapi.protechmm.com. The dashboard is at
https://kilotaxiapi.protechmm.com/admin and the API is under /api/v1.

The workspace's `kilotaxi-api-deploy.tar.gz` contains the API and the built
dashboard for this release. Extract it into the server's application directory,
then follow the first-installation steps below. The archive excludes local
credentials, databases and installed dependencies.

### Build the dashboard

From the repository root, build the React assets before deploying the API.

~~~sh
cd web
npm ci
npm run build
~~~

This writes the dashboard to `api/public/dashboard`. Include that directory
when uploading the API. Node is only needed where the dashboard is built.
Rebuild it whenever the dashboard changes.

### First installation

Use PHP 8.4.1 or newer with the SQLite PDO extension, Composer, and a web server
with PHP support. Point the domain's document root at `api/public`. Configure
HTTPS with a valid certificate and redirect HTTP to HTTPS. Route requests that
do not match a file to `public/index.php`. Keep the project root, environment
file and database outside the public document root.

On the server, from the API directory, for a fresh installation only

~~~sh
cp .env.production.example .env
composer install --no-dev --optimize-autoloader
php artisan key:generate --force
touch database/database.sqlite
php artisan migrate --force
php artisan fleet:admin
php artisan optimize
~~~

The administrator command prompts for a name, email and a password of at least
12 characters. Use a unique strong password. Do not upload the local `.env`,
SQLite database or local administrator credentials.

Give the PHP process write access to `storage`, `bootstrap/cache` and the
SQLite database directory. Keep the database on persistent local storage and
back it up regularly using SQLite's backup facilities. This configuration is
for one server. Keep `APP_KEY` stable across deployments and protect it with
your backups, since existing fare authorizations depend on it.

For later releases, preserve the server's `.env` and database, deploy the new
code and dashboard assets, then run

~~~sh
composer install --no-dev --optimize-autoloader
php artisan config:clear
php artisan migrate --force
php artisan optimize
~~~

Verify `/api/health`, open `/admin`, and sign in with the server administrator.
Set the hotline and fare values in the dashboard, then create a driver account.
Use the web server's HTTPS and PHP configuration for production. The Artisan
development server is intended for local use.

### Fare update

The default fare is 1,500 MMK plus 700 MMK per km from the first meter.
Pickup waiting adds 1,000 MMK per completed 5-minute block. Both block values
are editable in Fare settings. New fares have no minimum fare. The default
rounding increment is 1 MMK.

Deploy the updated API and dashboard, run the migration, and update the mobile
app together. The migration updates the original shipped default preset when
its original rates still match. Review any customized presets in Fare settings,
especially included distance and rounding. Existing authorized trips retain
their original calculation when synced. Older app versions must update before
downloading new rates.

### Road matching

Trip details show the recorded GPS trace. To display a road-matched trace,
run an OSRM backend with driving data for the fleet's operating area and set
`OSRM_URL` in the server's `.env`, for example `http://127.0.0.1:5000`.
Then run `php artisan config:cache`. Use an OSRM service you control because
matching sends recorded coordinates and timestamps to it.

The dashboard requests matching when an administrator opens a completed trip.
It labels the GPS trace when matching is unavailable or uncertain. Matching
does not change the stored GPS points or the fare. The mobile live view shows
recorded GPS points. The [OSRM match API](https://project-osrm.org/docs/v26.5.0/http#match-service)
describes the service.

Dashboard map tiles currently use OpenStreetMap's public tile service. Review
the [tile usage policy](https://operations.osmfoundation.org/policies/tiles/)
and choose a suitable provider or self-hosted tiles for fleet-scale use.
