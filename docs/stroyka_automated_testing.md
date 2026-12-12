# STROYKA automated QA

This is the local QA harness for QA 01 and QA 02, not a declaration of
complete E2E coverage. See the [master matrix](stroyka_master_qa_matrix.md).
No Firebase credentials or cloud setup are required. Budget: GBP 0.

## Run locally

Use the repository Flutter SDK constraint, Node 24, Firebase CLI 15.x,
JDK 21+, Chrome and the locked Functions dev dependencies. Install Flutter
packages and `npm ci` under `functions/` when dependencies are not already
cached. On this Mac the Android Studio JDK can run the current emulator.
The first run may download emulator binaries and a pinned set of official
Firebase JavaScript modules from gstatic. The Web runner caches and serves
those modules on loopback, and its Chrome wrapper blocks external DNS.
These are not calls to live app backends. Do not use a paid device farm,
billing credentials or API keys.

```sh
node scripts/qa/run.cjs smoke
node scripts/qa/run.cjs flutter
node scripts/qa/run.cjs backend
node scripts/qa/run.cjs backend functions/test/mobile_offer_rules.test.js
node scripts/qa/run.cjs browser test/web_auth_presentation_test.dart
node scripts/qa/run.cjs web
STROYKA_QA_TEST_NAME='Provider|390px' node scripts/qa/run.cjs web
node scripts/qa/run.cjs all
node scripts/qa/run.cjs android
node scripts/qa/run.cjs ios
node scripts/qa/run.cjs cross-platform  # same demo data across Android/Chrome/iOS
node scripts/qa/run.cjs full           # full regression plus cross-platform suite
```

`flutter`, `browser`, `backend` and `web` accept explicit test-file paths.
Run one emulator suite at a time; it owns fixed local ports and starts from
empty state. The cross-platform suite runs sequentially with the same data:
Chrome writes the event and Provider draft; Android opens the event and
sends a chat message; iOS edits the event and replies; a new Chrome client
verifies both. Browser-widget and Node steps can be selected separately. For
diagnostics use the ignored `build/qa/<run>/` logs and JSON/Markdown reports.
Never direct this runner to either hosted project.

## Local environment

| Service | Loopback port |
| --- | --- |
| Emulator Hub | 14400 |
| Authentication | 19099 |
| Firestore | 18080 |
| Storage | 19199 |
| Functions (auth/workspace and catalogue callables only) | 15001 |
| Cached Firebase JS SDK modules for the browser | 14557 |

`demo-stroyka-qa` is reserved for new multi-client QA; the legacy Rules
suite uses `demo-stroyka-services` for cross-service Storage Rules that refer
to its project. The CLI uses a new ignored config directory, excludes live
credential variables, and uses copied unmodified Rules. Firebase SDK initializers
require the exact demo project and bind to local endpoints before use. The
fixture seeder verifies the environment and the local Emulator Hub before
initializing Admin SDK. Runtime allowlists the auth/workspace callables,
blocks external HTTP/fetch and supplies only inert local secret placeholders.
This is not a generic network sandbox for untrusted code. Do not expose the
emulators or add new callable bindings without auditing their integrations.

The fixture seed provisions two Workers, two Employers, Basic, Professional
and Featured Providers, inactive/expired cases and an Admin with fixed IDs
and reserved-domain emails. There are deterministic sample vacancies, sites,
applications/offers, teams, messages, events, assignments, reviews, an image
and real catalogue seed data. Fixtures are scaffolding: a seeded record is
not proof that its business flow works. The demo registry is emptied when
the emulators exit; no hosted cleanup exists. Timestamps are anchored in
Europe/London with a fixed sample epoch and broad active intervals.

The REST isolation probe is independently reported. It creates a Provider
through Auth and the actual Functions emulator, reauthenticates in a new
session, reads the persisted private profile, and verifies that a separate
Worker session and an anonymous request receive HTTP 403. This proves
backend persistence and authorization, not frontend behavior.

## Baseline measurements

| Suite | Cases | Elapsed on the QA Mac |
| --- | ---: | ---: |
| Flutter VM regression | 475 passed; 7 emulator-only tests skipped by design | 22.7 s |
| Node business/Firestore/Storage Rules | 119 passed | 29.2 s including startup |
| Chrome widget regression | 179 passed | 71.2 s |
| Auth/Firestore/Storage/Functions fixture seed and REST probe | Passed | 4.3 s + 0.5 s after startup |
| Chrome with local Firebase SDK | 7 passed: 3 registration/draft checks and 4 responsive sign-ins | 8 s browser test time, 43.9 s including startup/build/seed |

Inventory at the starting SHA: 81 files in `test/` (unit and widget),
one legacy Web entry test outside the default suite, 34 Node test files
(unit, backend/workflow emulator and Rules), and no application-level
native integration suites. The Chrome baseline runs a subset of the same
Dart files; do not add it to the unique test count.

## Evidence boundaries

The QA browser smoke uses Flutter test input against real application widgets
and real Firebase SDKs rendered in Chrome. It does not claim WebDriver pointer
input, durable browser storage across restart, or an independently verified
full deployment. Worker/Employer smoke stops
at legal onboarding after checking the draft from the server; it does not
treat email/phone verification as complete. Provider smoke checks a separate
account and its private workspace. No physical device was used.

Native QA uses Flutter `integration_test` and a debug-only test entry point,
not the production entry point. Boot a local Pixel AVD and/or an iOS
Simulator before running the commands; optional
`STROYKA_QA_ANDROID_DEVICE` and `STROYKA_QA_IOS_DEVICE` select only local
emulators. A physical device is rejected.

- Android disables the Google Services Gradle plugin for the explicit QA
  build, uses the `.qa` app ID, and allows HTTP for its debug emulator routes.
  The runner checks the APK package and absence of Firebase resource keys
  before installing. It uses `10.0.2.2` to reach the host.
- iOS builds only for Simulator, then prepares an isolated copy: removes the
  production Firebase plist and provider URL/credential settings, sets the
  `.qa` bundle ID, verifies the result and uses ad-hoc simulator signing
  with a separate Simulator-only Keychain identity before installation.
  The source plist, production app ID and signing
  configuration never change. It uses `127.0.0.1` to reach the host.
- Before mounting the auth UI, the QA entry point requires the exact demo
  project and reachable emulator ports, configures all four FlutterFire
  SDKs and probes the local Functions SDK. Production startup, background
  messaging and real payment flows are not run. This does not assert
  system-wide network isolation or capture unrelated OS traffic.
- Firebase CLI requires JDK 21+; on the QA Mac its runner uses the Android
  Studio JBR. Gradle 8.14 uses JDK 17 via local QA configuration
  (`STROYKA_QA_GRADLE_JAVA_HOME` overrides); JDK 25 is incompatible with
  that Gradle. Native build and UI durations are reported separately, with
  failure screenshots and an explicit device result so a driver timeout
  cannot be reported as success.

See the [QA 02 report](stroyka_e2e_qa02_report.md) for actual scenario results
and remaining end-to-end gaps.

Use existing deterministic OpenAI and GoCardless mocks in the Node suites;
address lookup is stubbed in UI smoke. Real Sandbox, payment clearing, FCM
delivery, OAuth callbacks and actual microphone output are not emulated
end-to-end. The runner records text diagnostics and screenshot paths when a
painted failure frame can be captured; startup failures may have no image.
Add browser-native console/network capture and independent browser contexts
for multi-user journeys in the next stage.
