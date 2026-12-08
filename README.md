# Hail: Rider App

A Flutter rider app for a ride-hailing service, built for the Senior Flutter Developer take-home assessment. It covers the whole rider journey, from choosing a pickup to rating the driver. It runs fully offline against an in-process mock backend: a REST API, a WebSocket and a scripted driver simulation. Nothing is needed to try it except Flutter.

## Demo

This is a full ride, recorded on the iOS simulator with the simulation running at 2× speed. The rider picks a destination, compares ride types, confirms and requests. The app then finds a driver, the driver drives to the pickup, the trip runs, and it ends on the fare summary and rating.

<p align="center">
  <img src="docs/recording/ride_flow.gif" alt="Ride booking flow" width="280">
</p>

[▶ Watch the full-quality recording (MP4, 1 min)](docs/recording/ride_flow.mp4)

## Screenshots

| Home | Ride options | Confirm | Searching |
|---|---|---|---|
| ![Home](docs/screenshots/01_home.png) | ![Options](docs/screenshots/02_ride_options.png) | ![Confirm](docs/screenshots/03_confirm.png) | ![Searching](docs/screenshots/04_searching.png) |

| Driver assigned | Live trip | Summary | Driver cancelled | Simulation panel |
|---|---|---|---|---|
| ![Driver](docs/screenshots/05_driver_assigned.png) | ![Trip](docs/screenshots/06_trip_tracking.png) | ![Summary](docs/screenshots/07_ride_summary.png) | ![Cancelled](docs/screenshots/09_driver_cancelled.png) | ![Panel](docs/screenshots/08_simulation_panel.png) |

---

## Contents

1. [Demo](#demo) and [Screenshots](#screenshots)
2. [Setup](#setup)
3. [Environment configuration](#environment-configuration)
4. [Architecture](#architecture)
5. [Preventing duplicate and inconsistent state](#preventing-duplicate-and-inconsistent-state)
6. [Edge cases](#edge-cases)
7. [API documentation](#api-documentation)
8. [Tests](#tests)
9. [Known limitations](#known-limitations)
10. [AI tools disclosure](#ai-tools-disclosure)

---

## Setup

Requirements: Flutter 3.41 or later (Dart 3.11 or later), plus Xcode for iOS or the Android SDK for Android.

```bash
flutter pub get
```

```bash
flutter run
```

The app starts in **mock** mode by default, so no backend, keys or accounts are needed.

**Simulation panel.** In mock mode a **Simulation** tab sits on the right edge of every screen. It opens a panel that drives the backend into each edge case from the brief: offline, GPS paused, driver cancels, no drivers, server outage, failing requests, malformed responses, expired tokens, slow network or timeouts, and simulation speed.

## Environment configuration

Configuration is passed at build time with `--dart-define`, and read in `lib/core/config/app_config.dart`.

| Key | Values | Default |
|---|---|---|
| `APP_ENV` | `mock`, `staging`, `production` | `mock` |
| `API_BASE_URL` | REST base URL | `https://mock.hail.local` in mock mode |
| `SOCKET_URL` | WebSocket URL | `wss://mock.hail.local/ws` in mock mode |

To run against a real backend:

```bash
cp config/staging.json.example config/staging.json
```

```bash
flutter run --dart-define-from-file=config/staging.json
```

Real `config/*.json` files are git-ignored. The repository contains no API keys, passwords or credentials. The session token comes from the backend at runtime and is stored in `flutter_secure_storage`.

## Architecture

The app uses **feature-first clean architecture**, with **BLoC** for state management, **get_it** for dependency injection, **go_router** for navigation and **Dio** for HTTP.

```
lib/
├── app/                    composition root
│   ├── di/injection.dart   get_it registrations (mock vs real wiring)
│   ├── router/             go_router + redirect derived from ride state
│   ├── theme/              design tokens (colors, spacing, radius, breakpoints)
│   └── app.dart            MaterialApp, lifecycle listener, offline bar, notices
├── core/                   shared kernel, no feature knowledge
│   ├── config/  errors/  network/  realtime/  storage/  connectivity/
│   ├── domain/             GeoPoint, Place, RideCategory, FareBreakdown
│   ├── data/               shared JSON mappers
│   └── widgets/            design system: buttons, banners, state views, map, scaffold
├── features/
│   ├── auth/               session bootstrap + token refresh
│   ├── booking/            fare estimates, ride options, confirmation
│   ├── home/               home screen, nearby drivers
│   ├── places/             pickup / destination search
│   ├── ride/               active ride: searching → driver → trip → summary
│   └── splash/             session + active-ride restore
│       └── <feature>/
│           ├── domain/        entities, repository interfaces, use cases, pure services
│           ├── data/          models (JSON), data sources, repository implementations
│           └── presentation/  bloc/cubit, pages, widgets
└── mock_backend/           in-process server, Dio adapter, socket transport, sim panel
```

**Dependency rule.** `presentation` depends on `domain`, and `data` implements `domain`. Domain code imports neither Flutter nor Dio. Features talk to each other only through domain types. For example, `booking` hands a `Ride` to the `ride` feature's `ActiveRideBloc`.

**State management.**

| Bloc / Cubit | Scope | Responsibility |
|---|---|---|
| `BookingBloc` | app | route, estimates, selected category, booking submission and idempotency key |
| `ActiveRideBloc` | app | the single owner of the current ride: realtime events, REST refresh, cancel, location watchdog, lifecycle |
| `AppStartCubit` | app | session bootstrap and restoring an active ride after the app is killed |
| `ConnectivityCubit` | app | offline bar |
| `PlaceSearchBloc` | page | debounced place search (`switchMap` drops stale results) |
| `NearbyDriversCubit` | page | nearby cars on the home map, refreshed every 15 seconds |

Event concurrency is explicit. Submissions (`droppable`) ignore repeated taps, estimates (`restartable`) cancel an in-flight request when the route changes, and socket events (`sequential`) are applied in arrival order.

**Navigation follows state.** The ride screens are not pushed imperatively. A go_router `redirect` computes the right screen from `ActiveRideBloc.state.ride.status` (see `rideRouteFor`). Whatever the socket, a REST refresh or a restore after the app was killed decides, the UI shows the screen for that state, and Back cannot reach a screen that no longer applies.

**Networking.** The Dio stack, in `core/network`, is:

1. `AuthInterceptor` attaches the bearer token. On a 401 it runs one shared refresh, so concurrent 401s refresh only once, and retries the request once.
2. `RetryInterceptor` retries with exponential backoff and jitter, on timeouts, connection errors and 502, 503 or 504 responses. It retries only safe requests: GET, or a POST that carries an `Idempotency-Key`.
3. `mapDioException` converts every failure into a sealed `AppException`: `NetworkException`, `RequestTimeoutException`, `ServerException`, `UnauthorizedException`, `NotFoundException`, `ConflictException`, `ValidationException` or `UnexpectedResponseException`. Each carries a user-facing message and an `isRetryable` flag.
4. JSON is parsed with a strict `JsonReader`. A missing or ill-typed field becomes `UnexpectedResponseException` instead of a crash.

**Realtime.** `RideSocketClient` implements `RideTrackingRepository` over a `SocketTransport`: `WebSocketTransport` in production and `MockSocketTransport` in mock mode.

- On every connection it sends `auth` and then `subscribe`. The server answers with a full ride snapshot.
- Heartbeat pings run every 10 seconds. A socket that sends no frames for 25 seconds is treated as dead.
- It reconnects with exponential backoff and stops reconnecting when the ride ends.
- It can `pause()` and `resume()` with the app lifecycle.

**Mock backend.** `MockRideServer` implements the same REST and socket contract a real server would. It is plugged in underneath Dio through `MockHttpClientAdapter`, so interceptors, retries, error mapping and parsing all run for real. Switching to a real backend changes only the DI wiring.

## Preventing duplicate and inconsistent state

**Duplicate bookings are stopped at four layers.**

1. **UI.** The Request button shows a spinner and is disabled while a request is in flight. Back is blocked during submission.
2. **Bloc.** `BookingRideRequested` uses the `droppable()` transformer, so extra taps are discarded while one request is in flight.
3. **Idempotency key.** Each booking intent gets one UUID, stored in `BookingState`. It is reused on every retry: interceptor retries, the user tapping *Try again*, and a request after coming back online. It is replaced only when the rider changes the pickup, destination or category. The server replays the original ride for a key it has already seen.
4. **One active ride per rider.** If the response was lost and a new key is used anyway, the server returns `409 active_ride_exists` with the existing ride id. The `RequestRide` use case then fetches and returns that ride instead of failing.

Cancellation follows the same pattern: a `droppable` event, one idempotency key per ride, and an idempotent server endpoint.

**Inconsistent ride state.** All updates go through `ActiveRideBloc`, which passes them through `RideReconciler`.

- **Monotonic versions.** Each server snapshot carries a `version`. Snapshots with an older or equal version are ignored, so a late socket event cannot undo a newer REST response.
- **State machine.** `RideStatusMachine` defines the legal transitions. A newer snapshot whose status cannot follow from the current one, such as a missed event, triggers a **REST resync**. Missed intermediate states are fine as long as the new status is still reachable.
- **Terminal states are final.** Once a ride is `completed` or `cancelled`, nothing moves it back.
- **Ordered locations.** Driver locations carry a sequence number. Out-of-order or duplicate pings are dropped, and the sequence resets when a different driver is assigned.
- **Snapshots, not deltas.** Every status event carries the full ride, so missing one event never leaves partial state.
- **Resync triggers.** The client does a REST refresh after a socket reconnect, when the app returns to the foreground, and when the location watchdog fires.
- **Rider actions are validated twice.** The client blocks cancelling a ride that is in progress or completed, and the server enforces the same rule with `409 ride_in_progress` or `409 ride_already_completed`. On a 409 the app shows the reason and refreshes.

## Edge cases

Each case below can be reproduced from the simulation panel.

| Scenario | Behaviour |
|---|---|
| **Offline while booking** | The app checks connectivity first and shows an inline error that says retrying is safe. The idempotency key is kept for the retry. An offline bar appears app-wide. |
| **Multiple taps on Request** | The button is disabled, the bloc uses `droppable()`, and the idempotency key and the server's one-active-ride rule back this up. Exactly one ride is created; this is covered by unit, widget and contract tests. |
| **Driver cancels after accepting** | The server moves the ride from `driver_*` back to `searching`. The app shows "Your driver cancelled. We're finding you another one.", returns to the searching screen and gets re-matched. |
| **GPS updates stop** | A watchdog runs while the driver should be moving. After 10 seconds without a location, the map marker greys out, a "location delayed" banner appears, and the app refreshes over REST, no more than once per 10-second window. It clears on the next location. |
| **App backgrounded** | The socket is paused in the background. On resume the app reconnects, refreshes over REST and reconciles. If the app is killed, the active ride id is stored in SharedPreferences and the splash screen restores the ride and its screen. |
| **Unexpected API response** | Strict parsing turns the response into `UnexpectedResponseException`, and the UI shows an error with a retry. It does not crash. |
| **Cancelling a completed ride** | Blocked on the client with an explanation, and rejected by the server with `409 ride_already_completed`. |
| **Timeouts or server errors** | GETs and keyed POSTs are retried with backoff, then the UI shows an error state with a retry. |
| **Expired token** | A 401 triggers one shared session refresh, then the request is replayed transparently. |
| **Socket drops** | The app reconnects with backoff and shows a "Reconnecting…" banner. On reconnect it resubscribes, receives a snapshot and refreshes over REST. |
| **No drivers** | The ride ends as `cancelled` with reason `no_drivers_available`. The summary explains this and offers to go back home. |

## API documentation

All endpoints except session creation require `Authorization: Bearer <token>`. Errors share one envelope:

```json
{ "error": { "code": "ride_in_progress", "message": "Human readable", "details": {} } }
```

| Method | Path | Body or query | Response |
|---|---|---|---|
| POST | `/api/auth/session` | `{ "deviceId" }` | `{ "accessToken", "tokenType", "expiresIn" }` |
| POST | `/api/rides/estimate` | `{ "pickup": {lat,lng}, "dropoff": {lat,lng} }` | `{ "estimates": [FareEstimate] }` |
| POST | `/api/rides` | `{ pickup: Place, dropoff: Place, category, paymentMethod }`. **Requires the `Idempotency-Key` header.** | `201 { "ride": Ride }` |
| GET | `/api/rides/{id}` | | `{ "ride": Ride }` |
| POST | `/api/rides/{id}/cancel` | `{ "reason": "rider_cancelled" }` plus `Idempotency-Key` | `{ "ride": Ride }` |
| GET | `/api/drivers/nearby` | `?lat&lng&radiusKm` | `{ "drivers": [{ id, location, heading, category, etaSeconds }] }` |

Error codes:

| Code | Meaning |
|---|---|
| `400 idempotency_key_required` | The request needs an `Idempotency-Key` header. |
| `401 unauthorized` | The token is missing or expired. |
| `404 ride_not_found` | No ride exists with that id. |
| `409 active_ride_exists` | The rider already has an active ride. `details.rideId` names it. |
| `409 ride_in_progress` | The trip has started and can no longer be cancelled. |
| `409 ride_already_completed` | The ride is finished and can no longer be cancelled. |
| `422 invalid_request` | The request body is invalid. |
| `503 service_unavailable` | The server is unavailable; the request can be retried. |

**`Ride`.** Fields: `id`, `version`, `status`, `category`, `pickup`, `dropoff`, `estimatedFare`, `finalFare?`, `tripDistanceKm`, `tripDurationSeconds`, `paymentMethod`, `driver?`, `driverLocation?`, `driverHeading?`, `driverEtaSeconds?`, `cancellationReason?`, `createdAt`, `updatedAt`.

**Status lifecycle:**

```
requested → searching → driver_assigned → driver_arriving → driver_arrived → in_progress → completed
                ↑               │                 │                │
                └───────────────┴── driver cancels ┴────────────────┘
any state before in_progress → cancelled (rider_cancelled | no_drivers_available | system)
```

**Fares** are computed in `FareCalculator`:

```
total = max((base + perKm × km + perMin × min) × surge, minimumFare) + bookingFee
```

The total is rounded to the nearest PKR 10. Surge is clamped to between 1× and 3×.

**WebSocket protocol.** Frames are JSON text.

```
client → {"type":"auth","token":"…"}            server → {"type":"auth_ok"}
client → {"type":"subscribe","rideId":"…"}       server → {"type":"subscribed","rideId":"…"}
                                                server → {"type":"ride.updated","event":"snapshot","ride":{…}}
client → {"type":"ping"}                         server → {"type":"pong"}

server → {"type":"ride.updated","event":"driver_assigned","ride":{…}}
server → {"type":"driver.location","rideId":"…","location":{lat,lng},"sequence":42,"heading":87.5,"etaSeconds":180}
server → {"type":"error","code":"unauthorized"|"subscribe_failed"|"bad_frame"}
```

The `event` field on a `ride.updated` frame is one of: `snapshot`, `searching`, `driver_assigned`, `driver_arriving`, `driver_arrived`, `driver_cancelled`, `ride_started`, `ride_completed`, `ride_cancelled`.

The mock implementation is in `lib/mock_backend/mock_ride_server.dart`.

## Tests

To run the tests:

```bash
flutter test
```

To run the analyzer:

```bash
flutter analyze
```

The suite has 68 tests and runs in a few seconds, with no device needed.

| File | What it covers |
|---|---|
| `test/features/booking/fare_calculator_test.dart` | Fare estimation: per-category maths, minimum fare, surge and clamping, rounding, invalid input, route estimation |
| `test/features/booking/booking_bloc_test.dart` | Booking flow: estimates, the error-then-retry path, duplicate taps creating one request, offline keeping the key, retries reusing the key, a category change resetting the key, active-ride conflict recovery |
| `test/features/ride/ride_status_test.dart` | Status transitions: the state machine and the reconciler (stale versions, foreign rides, resync, terminal finality) |
| `test/features/ride/active_ride_bloc_test.dart` | Cancellation and live tracking: lifecycle, out-of-order events, driver cancel, location sequencing and staleness, cancel success, a double tap, blocking a completed-ride cancel, conflicts, retrying with the same key, reconnect refresh, background and foreground |
| `test/core/api_client_test.dart` | API error handling: the retry policy, idempotent POST retries, timeouts, offline, 404 and 409 mapping, 401 refresh, malformed bodies |
| `test/mock_backend/mock_backend_contract_test.dart` | End-to-end through the real Dio stack against the mock server: idempotent create, one active ride, cancel rules, token refresh, 503 retry, socket snapshots and events |
| `test/widgets/booking_pages_test.dart` | Widget tests: ride options (prices, selection, error and retry), confirmation (three taps make one booking, offline banner), ride summary |

## Known limitations

- **Map.** It is a custom-painted schematic map with no map SDK, so no API key is needed. Routes are simple L-shaped paths, not road routing.
- **Places and location.** There is a fixed catalogue of 12 Karachi places, and the "current location" is fixed. No geocoding or device GPS permission flow is implemented.
- **Auth.** The mock auth issues an anonymous device session. There is no sign-up, OTP or profile.
- **Payments.** Cash only. Call and Message on the driver card are placeholders.
- **Backend.** The backend is in-process and its state lives in memory, so it resets when the app restarts. The REST and socket contract is real, but only `WebSocketTransport` has not been run against a live server.
- **Background tracking.** The app reconciles when it returns to the foreground. It does not track while backgrounded or send push notifications.
- **Localisation and accessibility.** The app is English only. Basic semantics are in place, but no full accessibility audit has been done.
- **Simulation panel.** In mock mode the Simulation tab can overlap part of the bottom panel on small screens.

## AI tools disclosure

This project was built with the help of **Claude Code** (Anthropic), an AI coding assistant. AI assistance was used for:

- scaffolding the project structure
- implementing features and the mock backend
- writing tests
- drafting this README

I directed the architecture and technology choices: feature-first clean architecture, BLoC, get_it, an idempotency-based booking design and a state-driven router. I reviewed the generated code and ran the app on the iOS simulator to check each flow and the edge-case simulations. The screenshots above come from those runs.
