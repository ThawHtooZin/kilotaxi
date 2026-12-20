# Kilo Taxi Admin

React and Vite dashboard styled with Tailwind CSS.

~~~sh
npm ci
npm run dev
~~~

Set `VITE_API_URL` in `.env.local` to the Laravel API base URL, for example `http://localhost:8000/api/v1`. Create an administrator with `php artisan fleet:admin` in the API project, then sign in. The dashboard requires a verified administrator session.

~~~sh
npm run build
~~~

The dashboard manages phone-based driver accounts, fare presets, extra charges and the passenger hotline. It shows submitted trips and revenue.
