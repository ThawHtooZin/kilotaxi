# Kilo Taxi mobile meter

Status: collaborative draft, 20 December 2026

This draft captures the new mobile-first flow. Earlier specifications remain available for reference. The current scope covers the driver meter, the customer hotline, and the API and dashboard functions needed to support them. Fare policy details below remain open for review.

## 1. People and access

| Person | Access |
| --- | --- |
| Customer | Choose Customer and see the taxi hotline on a white screen. Tapping the number opens the phone dialer. |
| Driver | Sign in with a phone number and password supplied by an administrator. Access the meter and their completed trips. |
| Administrator | Create, read, update, disable and delete driver accounts. Set the hotline, fare rates and extra-charge presets. Review completed trips. |

There is no customer registration, booking or payment flow in this version. Drivers cannot change the rates on the phone. Administrator sign-in remains in the existing web dashboard.

## 2. Mobile screens

### Role selection

Show the Kilo Taxi identity and two choices, Driver and Customer. Driver opens sign-in or the meter if a saved session is available. Customer opens the hotline page.

### Customer hotline

Use a white screen with the configured phone number centered. Include a small back control for returning to role selection. Cache the last number received from the API. If no number has ever been configured or fetched, show an unavailable message that can be tapped to retry.

### Driver sign-in

Show phone and password fields, a password visibility control, and Sign in. Display an error for invalid credentials or an unreachable server. There is no sign-up or email field. Store the issued session token in secure storage. Driver names and vehicle details are optional in the admin form.

### Meter

Use a custom dark interface with an amber fare display, large numbers, clear status, and large actions. Show distance in km, waiting time in minutes and seconds, speed in km/h, GPS status, and the recorded route. The large map centers on the driver's current location as soon as a fix is available, including before pickup. Show location permission and availability states, and allow the driver to recenter after moving the map.

| State | Main action | Behavior |
| --- | --- | --- |
| Ready | Start waiting | Snapshot the current admin fare and start the waiting clock. |
| Waiting | Get in | Ensure location permission and begin GPS distance recording when the passenger boards. |
| Driving | Finish trip | Stop recording after confirmation, save the final fare and route, and show the summary. |
| Recovered | Resume trip | Resume a locally recovered trip after an app restart. |

A driver can add a configured extra charge while waiting or driving. The picker shows its label and price, such as +1 passenger or extra luggage. Added items can be removed before finishing. Cancel trip requires confirmation and discards the current record.

The driver can open trip history and inspect a completed trip's fare breakdown and recorded route.

## 3. Fare calculation

The admin supplies a base fare, price per km, free waiting time in minutes, and charge per additional waiting minute. The admin can configure fixed-price extra charges and enable or disable each preset. Amounts are in MMK. Distance is charged from the first meter. Final fares round up to 50 MMK.

The calculation uses the fare snapshot from the start of the trip.

1. Begin with the base fare.
2. Charge for all distance proportionally to meters traveled.
3. Accumulate waiting before pickup and during the trip. Charge for completed minutes beyond the configured free allowance. In waiting mode total time continues and distance does not increase.
4. Add the selected fixed-price extras.
5. Round up to the next 50 MMK. New fares have no minimum fare.

With a 1,500 MMK base and 700 MMK per km, 0.2 km costs 1,650 MMK after rounding. A 2 km trip costs 2,900 MMK. With 10 free waiting minutes and a rate of 200 MMK per minute, 11 completed waiting minutes add 200 MMK.

The current draft charges waiting before pickup. Whether stopped traffic during a trip should also count as waiting is open. The earlier fare configuration has a speed threshold field, retained for compatibility, which this flow does not use to charge during driving.

Each trip retains the fare snapshot used at its start. Admin changes apply to subsequent trips. The current implementation allows repeated selection of an extra. Whether +2 replaces or adds to +1 remains open.

## 4. Location and synchronization

- Show the current location when the driver meter opens. Record timestamped GPS points during driving. Connect successive valid points into a polyline in capture order. Do not calculate a suggested route.
- Ignore poor-accuracy readings, stationary drift and implausible jumps. Preserve a break when tracking resumes after an interruption.
- Store the active trip, points and completed trips in local SQLite. GPS capture and fare calculation can continue without map tiles or an API connection.
- Submit completed trips, fare snapshots, extras and recorded points to the API. Retry unsynced trips for the same signed-in driver. A client trip ID prevents duplicate submissions.
- The API issues a driver-specific encrypted fare authorization with each configuration download. The server checks the submitted rates and extras against it and recalculates the total. Older trips without an authorization remain local until a migration policy is agreed.
- Keep completed trip records when an administrator deletes a driver. The account is disabled and its tokens are revoked.
- Platform permissions and power management can interrupt background tracking. Verify screen-lock behavior on real iOS and Android devices before relying on it.

OpenStreetMap data is available for use, while its public tile service has usage limits and no uptime guarantee. Show attribution and review the [tile usage policy](https://operations.osmfoundation.org/policies/tiles/) before production rollout. Choose a suitable tile provider or host tiles for fleet-scale use.

## 5. Supporting administration

The existing React dashboard provides driver management, fare settings, hotline settings and trip history. Extra-charge presets are managed in Fare settings. Laravel provides phone/password login for drivers, token-protected configuration and trip submission, plus admin-only management endpoints. The API uses SQLite in local development.

The dashboard trip detail shows recorded GPS points. With a configured self-hosted OSRM service, it can display a road-matched trace for completed trips. Matching leaves the original points and fare unchanged. The live mobile map shows the recorded GPS trace.

## 6. Acceptance checks

- Customer sees only the hotline content and back control, and tapping the number opens the dialer.
- A driver can sign in using an admin-created phone/password account. Disabled accounts cannot sign in.
- Starting waiting advances the clock. The fare increases after each completed waiting minute. Get in begins GPS tracking after permission is granted. Waiting during a trip stops distance accumulation while total time continues.
- A configured extra updates the total and can be removed.
- Finishing saves the breakdown and actual route to local history. The API receives the completed trip when available.
- Repeated sync does not duplicate the trip. Changing rates during a trip leaves its snapshot unchanged.
- A recovered active trip can be resumed or canceled.

## 7. Decisions for our next discussion

1. Waiting after pickup is selected by the driver. Stops in traffic do not automatically start waiting.
2. What exact extra-charge buttons should appear? Please share the example image when ready. Should +2 passengers replace +1 or be added separately?
3. Final fares round up to 50 MMK.
4. Should drivers be able to end a trip when GPS never became available, and how should the app flag it?
5. What language should the first release use, English, Burmese or both?

## 8. Reference screens

- [Kilo Taxi Myanmar](https://play.google.com/store/apps/details?id=com.ktm.driver&hl=en) publishes driver screens and describes distance/time calculation, journey history and summaries.
- [Excellent Taxi](https://play.google.com/store/apps/details?id=com.winaung.taxidriver) describes distance/time calculation and trip history. Its bill printing is outside this draft.
- The supplied meter screenshot informed the large fare, distance, waiting and speed displays. The visual design here uses its own colors, shapes and controls.

The public listings and screenshots describe visible features. Their internal implementation is unknown.

## 9. Design preview

These iPhone simulator screens use illustrative data.

- [Role selection](screens/role-selection.png)
- [Driver sign-in](screens/login.png)
- [Customer hotline](screens/customer.png)
- [Waiting meter](screens/waiting.png)
- [Extra-charge picker](screens/extras.png)
- [Driving meter and sample route](screens/driving.png)

## 10. Screen behavior and edge cases

| Screen | Action | Result |
| --- | --- | --- |
| Role selection | Driver | Open sign-in or the saved driver's meter. |
| Role selection | Customer | Open the white hotline screen. |
| Hotline | Tap number | Open the device dialer. Back returns to role selection. |
| Sign-in | Submit | Authenticate with phone and password. Keep the form open on failure. |
| Ready | Start waiting | Save a local trip with its fare configuration and start the clock. |
| Waiting | Extras | Show the admin's enabled charges as large buttons with prices. |
| Waiting | Get in | Ensure location permission, then start recording the route and distance. |
| Driving | Finish trip | Ask for confirmation, stop location capture, save the result and open the summary. |
| Summary | Done | Return to the ready meter. |
| History | Select trip | Show the saved fare breakdown and recorded route. |

The driver can remove an added extra from the picker before finishing. The app asks for confirmation before discarding a trip. Signing out requires finishing or canceling the active trip first.

If location permission is denied, the app stays in the waiting state and explains that location is required. During a drive, unavailable or low-accuracy GPS is shown in the route status. The app keeps the last valid points and does not invent a route through gaps. The current build permits finishing without a GPS fix, which remains a product decision.

The map uses OpenStreetMap tiles and attribution when online. The line is drawn from recorded points. GPS can be recorded without map tiles. The current design uses the live speed reported or inferred from GPS, and shows a dash when driving speed is unavailable.

## 11. API and data

All paths below are relative to /api/v1. Admin and driver endpoints require the appropriate bearer token.

| Endpoint | Purpose |
| --- | --- |
| GET /contact | Read the public hotline. |
| POST /driver/login | Exchange phone and password for a driver token and configuration. |
| GET /driver/config | Refresh the driver profile, fare, enabled extras and hotline. |
| POST /driver/logout | Revoke the current driver token. |
| POST /driver/trips | Submit a completed trip with a client ID, timestamps, distance, waiting time, fare, extras and route points. |
| GET, POST /admin/drivers | List and create driver accounts. |
| GET /admin/drivers/{id} | Read a driver account. |
| PATCH, DELETE /admin/drivers/{id} | Update, disable or delete an account. |
| GET, POST /admin/fares | List and create fare presets. |
| PATCH /admin/fares/{id} | Edit a fare preset. |
| GET, POST /admin/extra-charges | List and create extra-charge presets. |
| PATCH, DELETE /admin/extra-charges/{id} | Edit or delete an extra-charge preset. |
| GET, PATCH /admin/settings | Read and update the hotline and default fare. |
| GET /admin/trips | List completed trips. |
| GET /admin/trips/{id} | Read a trip including its recorded route points. |

Driver passwords are hashed on the server. Disabling or deleting a driver revokes their tokens. Changing the phone or password also revokes existing tokens. Deleting a driver retains their completed trips.

The server verifies each submitted fare against the encrypted authorization issued with that driver's configuration. A cached authorization has no expiry in the current draft, allowing offline trips to sync after a rate change. The team should decide how long old rates may remain valid before production. Rotating the API application key invalidates cached authorizations.

## 12. Scope and validation

The current mobile flow excludes customer booking, payments, receipts, printer setup, earnings reports and driver-editable fare settings. The existing dashboard is used for the minimum supporting controls. Dashboard layout and route visualization can be designed together later.

Automated checks cover distance charges, completed waiting blocks, rounding, trip recovery data, driver account creation, login, account disabling, fare verification and duplicate submissions. A simulator build verifies screen rendering. Real-road GPS accuracy, background behavior and low-connectivity recovery still need device testing.
