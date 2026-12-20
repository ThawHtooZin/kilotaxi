# Kilo Taxi

A phone-based taxi meter, a React administration dashboard and a Laravel API.

## Projects

| Folder | Stack | Purpose |
| --- | --- | --- |
| [web](web/README.md) | React, Vite, Tailwind CSS | Fleet administration |
| [api](api/README.md) | Laravel, Sanctum, SQLite | Accounts, pricing and trip records |
| [mobile](mobile/README.md) | Flutter, SQLite | Driver meter and customer hotline |

Drivers sign in with an administrator-created phone number and password. The app caches fare settings and records trips locally, then submits completed trips and GPS points when connected.

## Start locally

### API

Requires PHP 8.4.1 or later with SQLite and Composer.

~~~sh
cd api
composer install
cp .env.example .env
php artisan key:generate
touch database/database.sqlite
php artisan migrate
php artisan fleet:admin
php artisan serve
~~~

Copy the example environment and generate a key only on a fresh installation. The admin command prompts for a name, email and password.

### Dashboard

Requires Node 20.19+ or 22.12+.

~~~sh
cd web
npm ci
npm run dev
~~~

Open the Vite URL and sign in with the administrator account. Set `VITE_API_URL` in `web/.env.local` if the API is not at `http://localhost:8000/api/v1`.

### Phone

~~~sh
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=https://YOUR_API_HOST/api/v1
~~~

Create a driver in the dashboard and sign in on the phone. Set the hotline, default fare and extra charges in the dashboard. The phone requests location permission at pickup.

For local development, Laravel can listen on the LAN with `php artisan serve --host=0.0.0.0`. A physical phone needs a reachable address. Android emulators can use `http://10.0.2.2:8000/api/v1`. Use HTTPS for deployed servers. Local HTTP may require a development transport exception on iOS.

The debug build includes **Preview meter design** on the driver sign-in screen. Preview trips use a separate local database and never sync.

## Production

Build and deploy the dashboard with Laravel using the
[production deployment instructions](api/README.md#production-deployment).
The dashboard is at https://kilotaxiapi.protechmm.com/admin.

Run `flutter run --release` from `mobile` to connect to
https://kilotaxiapi.protechmm.com/api/v1 by default.

## Specifications

- [Current mobile meter draft](specs/002-mobile-meter/spec.md)
- [Earlier meter specification](SPECIFICATION.md)
- [Earlier operations specification](specs/001-taxi-operations/spec.md)
- [Earlier implementation plan](specs/001-taxi-operations/plan.md)
- [Earlier tasks](specs/001-taxi-operations/tasks.md)

Spec Kit is configured in `.specify/` with Codex skills in `.agents/skills/`.
