<div align="center">

# Horilla HR Mobile

**The open-source HR app for your whole team: clock in, apply for leave, approve requests and keep up with the company, from your phone.**

[![CI](https://github.com/horilla/horilla-hr-mobile/actions/workflows/ci.yml/badge.svg)](https://github.com/horilla/horilla-hr-mobile/actions/workflows/ci.yml)
[![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Platforms](https://img.shields.io/badge/platforms-iOS%20%7C%20Android-1C1C1C)](#getting-started)
[![License: LGPL v2.1](https://img.shields.io/badge/license-LGPL%20v2.1-C43D28)](LICENSE)

<img src="docs/screenshots/hero.png" alt="Horilla HR Mobile: approvals, home and announcement screens" width="100%">

</div>

Horilla HR Mobile is the companion app for [Horilla HR](https://github.com/horilla/horilla-hr), a free and open-source HRMS. It connects to **your own Horilla server**, self-hosted or cloud, and puts the everyday parts of HR in your pocket. The whole app adapts to who signs in: employees see their own day, and managers also get an approvals inbox and a live view of their team.

## Features

**For everyone**

- **One-tap punch in and out**, with geofencing when your company uses it, and an optional face-presence check before a punch.
- **A live workday**: hours worked today, breaks and overtime, and a monthly hour account.
- **Leave**: balances at a glance, a calendar-based apply flow that shows holidays, allocation requests, and the status of every request.
- **Attendance corrections** for a missed or wrong punch, sent to your manager for approval.
- **Requests**: shift and work-type changes, assets and expense claims.
- **Payslips**: every month, with earnings and deductions broken down.
- **Announcements**: the full company feed with an unread marker; opening one marks it read.
- **Notifications and a people directory.**
- **Biometric unlock**: Face ID or fingerprint to reopen the app.

**For managers**

- **Approvals inbox**: leave, allocations, shift and work-type changes, attendance fixes and expenses in one queue, with a clash warning when a leave overlaps others in the team. Approve or reject in one tap, with a few seconds to undo.
- **My team**: who has checked in, who is on leave, and which days this week the team is stretched thin.

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/home.png" width="190" alt="Home"><br><sub><b>Home</b></sub></td>
    <td align="center"><img src="docs/screenshots/attendance.png" width="190" alt="Attendance"><br><sub><b>Attendance</b></sub></td>
    <td align="center"><img src="docs/screenshots/leave.png" width="190" alt="Leave"><br><sub><b>Leave</b></sub></td>
    <td align="center"><img src="docs/screenshots/leave-apply.png" width="190" alt="Apply for leave"><br><sub><b>Apply for leave</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/approvals.png" width="190" alt="Approvals"><br><sub><b>Approvals</b></sub></td>
    <td align="center"><img src="docs/screenshots/team.png" width="190" alt="My team"><br><sub><b>My team</b></sub></td>
    <td align="center"><img src="docs/screenshots/announcements.png" width="190" alt="Announcements"><br><sub><b>Announcements</b></sub></td>
    <td align="center"><img src="docs/screenshots/announcement.png" width="190" alt="Announcement detail"><br><sub><b>Announcement</b></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/notifications.png" width="190" alt="Notifications"><br><sub><b>Notifications</b></sub></td>
    <td align="center"><img src="docs/screenshots/me.png" width="190" alt="Profile"><br><sub><b>Me</b></sub></td>
    <td></td>
    <td></td>
  </tr>
</table>

<sub>The screenshots use sample data and are generated from the code. See <a href="#screenshots-are-code">Screenshots are code</a>.</sub>

## Getting started

### Using the app

The app works with **Horilla HR 1.4 and later**, including every Horilla 2 release. It signs in with your normal Horilla username and password.

Servers older than Horilla 2.1.8 lack the API the app was designed around, so the app adapts. On those servers:

- **Sign-in expires** when the server's token does (30 days on Horilla 1), and you sign in again. There is no silent renewal.
- **Leave rejection happens on the web.** Horilla 1's reject endpoint updates the wrong person's leave balance, so the app does not call it. Approving works.
- **Break time isn't shown**, because those servers don't report it.
- Your role and permissions are read from the server's permission checks rather than a single manifest, and the home screen is assembled from several requests.

Horilla 1.6.0 can't be used because of a sign-in bug in that release; update it to 1.6.1. Horilla 1.3 and earlier aren't supported.

1. Open the app and enter your server's address, for example `hr.yourcompany.com`.
2. Sign in.

`https://` is the default. Plain `http://` is accepted only for private network addresses, such as a server on your office LAN, and the app warns you when a connection isn't encrypted.

### Running from source

Requirements: [Flutter](https://docs.flutter.dev/get-started/install) 3.47 or later, plus Xcode for iOS or Android Studio for Android.

```bash
git clone https://github.com/horilla/horilla-hr-mobile.git
cd coagro-rh-mobile/horilla_mobile
flutter pub get
flutter run
```

The sign-in screen starts on Coagro RH in production, `https://rh.coagro.work`. Tap **change** next to the server to type another, or set it at launch with `--dart-define=HORILLA_HOST=...`.

Release builds need no define, since production is the default:

```bash
flutter build apk --release      # Android
flutter build ipa --release      # iOS
```

#### Signing in: CoagroID, Microsoft and the WhatsApp code

The sign-in screen offers the same ways in as the other Coagro systems, all checked against the organisation's identity:

| Way in | How it works |
|---|---|
| **CoagroID** | OIDC authorization code + PKCE against Keycloak (realm `coagro`) in the system browser. The id_token is traded at `POST /api/v1/auth/keycloak/` for the server's own tokens. |
| **Microsoft** | The same flow with `kc_idp_hint=entra`, so Keycloak goes straight to Microsoft. |
| **WhatsApp code** | `POST /api/v1/auth/whatsapp/request/` sends a code to the WhatsApp of an approved self sign-up; `POST /api/v1/auth/whatsapp/verify/` trades it for tokens. Same rules as the website. |
| **Emergency entry** | The local Horilla username and password, behind the link at the bottom, for the instance's administrators. |

Sign-out forgets the session on the device first, then blacklists the refresh token on the server and ends the Keycloak session.

Keycloak needs one client for the app, `coagro-rh-mobile` in the realm `coagro`:

- Client authentication **off** (public client), Standard flow **on**, everything else off.
- PKCE method **S256**.
- Valid redirect URI `br.coagro.rh:/oauthredirect` (registered in `android/app/build.gradle.kts` and `ios/Runner/Info.plist`).
- The Microsoft identity provider keeps its alias `entra`.

The server must know the client too: `OIDC_MOBILE_CLIENT_ID=coagro-rh-mobile` (empty turns CoagroID and Microsoft off in the app). To point a build at another Keycloak: `--dart-define=KEYCLOAK_ISSUER=...` and `--dart-define=KEYCLOAK_CLIENT_ID=...`. The web build is a preview and has no Keycloak sign-in.

#### Signing in to a local server

Start the Horilla server from the parent repository (`docker compose up`, served on `http://localhost:8000`), then run the app in the browser:

```bash
flutter run -d chrome --web-port=8080 --dart-define=HORILLA_HOST=http://localhost:8000
```

Sign in with your normal Horilla username and password (under **Emergency sign-in**). If you get **"No connection"**, check these:

- **Type the address with `http://`.** Without it the app uses `https://`, which the local server doesn't answer.
- **Don't use the demo server from the browser.** `hr.demo.horilla.com` doesn't allow cross-origin (CORS) requests, so a browser build pointed at it always fails.
- **Keep `--web-port=8080`.** The app remembers the last server in the browser's storage, and that storage is tied to the port. Without a fixed port, `flutter run` picks a new one each time, the app forgets your server and goes back to the demo.

The local server only accepts the addresses in `ALLOWED_HOSTS` (in the parent repo's `docker-compose.yml`): `localhost`, `127.0.0.1` and `host.docker.internal`. To reach it from another address, such as a phone on the same network, add that address there first. Otherwise Django answers `400 Bad Request`.

Don't have a Horilla server handy? Run the **preview build**. It runs the real app on sample data, with no server or sign-in:

```bash
flutter run -t lib/main_preview.dart
```

## How it's built

| | |
|---|---|
| **State** | [Riverpod](https://riverpod.dev) with plain providers, no code generation |
| **Navigation** | [go_router](https://pub.dev/packages/go_router), where each tab keeps its own stack |
| **Networking** | [dio](https://pub.dev/packages/dio): one client whose interceptors handle token refresh, retries and error mapping |
| **Storage** | Tokens in the Keychain / Keystore via `flutter_secure_storage`, bound to the server that issued them |
| **Design** | A small token-based design system (`lib/core/theme`) and shared widgets; no Material cards or navigation bars |
| **i18n** | Every string goes through `flutter_localizations` (English for now; translations welcome) |

```
horilla_mobile/lib/
├── core/        # API client, auth/session, router, theme tokens
├── shared/      # reusable widgets (cards, buttons, top bar, toasts)
└── features/    # one folder per area; each has data/ (API + models) and ui/
    ├── home/  attendance/  punch/  leave/  requests/  payroll/
    ├── approvals/  team/  announcements/  notifications/
    └── employee/  facedetection/  auth/  shell/
```

The app talks to Horilla's REST API at `/api/v1/` on Horilla 2.1.8 and later, and at the unversioned `/api/` on older servers. It decides which at sign-in from `/health/` and stores that choice with the session (`ServerMode`). Screens never branch on it; only the data layer does. Parsing is deliberately defensive, because real servers vary: fields go missing, blanks arrive where nulls were expected, and older versions lack some endpoints. Where an endpoint may not exist on an older server, the app falls back instead of failing.

### Checks

```bash
dart format lib test tool
flutter analyze
flutter test
```

CI runs all three on every pull request.

### Screenshots are code

The images above are real data from `hr.demo.horilla.com`, rendered by a script that signs in for real and reads (never writes) before capturing each screen:

```bash
DEMO_HOST=https://hr.demo.horilla.com DEMO_USERNAME=... DEMO_PASSWORD=... \
flutter test tool/demo_screenshots.dart   # writes docs/screenshots/*.png
```

No server handy, or want the made-up sample data instead? `tool/readme_screenshots.dart` renders the same set from the preview build's fixed data, no sign-in required.

## Contributing

Contributions are welcome: bug reports, fixes, translations and new screens.

1. Fork the repo and create a branch from `master`.
2. Make your change, with a test if it touches logic (parsers, API handling, state).
3. Run the three checks above.
4. Open a pull request describing what changed and why.

For larger features, please open an issue first so we can agree on the approach. Server-side changes belong in [horilla/horilla-hr](https://github.com/horilla/horilla-hr).

**Security issues:** please don't open a public issue. Report them through [GitHub security advisories](https://github.com/horilla/horilla-hr-mobile/security/advisories/new).

## The previous app

This is a ground-up rewrite. The original app is preserved at the [`v1-legacy`](https://github.com/horilla/horilla-hr-mobile/tree/v1-legacy) tag.

## License

[LGPL-2.1](LICENSE), the same as Horilla HR.

<div align="center"><sub>Made by the <a href="https://www.horilla.com">Horilla</a> team and contributors.</sub></div>
