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
