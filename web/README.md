# Kilo Taxi Admin

React and Vite dashboard styled with Tailwind CSS.

~~~sh
npm ci
npm run dev
~~~

For development, set `VITE_API_URL` in `.env.local` if the Laravel API is not at `http://localhost:8000/api/v1`. Create an administrator with `php artisan fleet:admin` in the API project, then sign in. The dashboard requires a verified administrator session.

~~~sh
npm run build
~~~

The production build writes to `api/public/dashboard` and uses the same
origin's `/api/v1` endpoint. Laravel serves the dashboard at `/admin`.
See the [production deployment instructions](../api/README.md#production-deployment).

The dashboard manages phone-based driver accounts, fare presets, extra charges and the passenger hotline. It shows submitted trips and revenue.
