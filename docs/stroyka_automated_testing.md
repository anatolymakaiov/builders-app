# STROYKA automated QA

This is QA 01 of 03, a local harness and coverage audit, not a declaration of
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
node scripts/qa/run.cjs android    # BLOCKED until isolated APK exists
node scripts/qa/run.cjs ios        # BLOCKED until isolated simulator app exists
node scripts/qa/run.cjs cross      # BLOCKED until native QA targets exist
```

`flutter`, `browser`, `backend` and `web` accept explicit test-file paths.
Run one emulator suite at a time; it owns fixed local ports and starts from
empty state. Browser-widget and Node steps can be selected separately. For
diagnostics use the ignored `build/qa/<run>/` logs and JSON/Markdown reports.
Never direct this runner to either hosted project.

## Local environment

| Service | Loopback port |
| --- | --- |
| Emulator Hub | 14400 |
| Authentication | 19099 |
| Firestore | 18080 |
| Storage | 19199 |
| Functions (five auth/workspace callables only) | 15001 |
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

The Android SDK contains the Pixel 9 AVD and Xcode has multiple iOS runtimes.
Current native artifacts ship production Firebase resources that can load
before Dart. To enable Mobile, add dedicated emulator-only build variants
using distinct IDs and test Firebase resources, audit startup and messaging,
then run Flutter `integration_test` against the same loopback ports
(Android uses `10.0.2.2`; iOS simulator uses loopback). Add per-device logs
and failure screenshots after launch is proven safe. Do not modify existing
signing or replace native production files. This work and cross-platform
handoffs are not yet implemented.

Use existing deterministic OpenAI and GoCardless mocks in the Node suites;
address lookup is stubbed in UI smoke. Real Sandbox, payment clearing, FCM
delivery, OAuth callbacks and actual microphone output are not emulated
end-to-end. The runner records text diagnostics and screenshot paths when a
painted failure frame can be captured; startup failures may have no image.
Add browser-native console/network capture and independent browser contexts
for multi-user journeys in the next stage.
