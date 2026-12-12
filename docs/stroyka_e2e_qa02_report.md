# STROYKA QA 02: local E2E execution

Baseline: `041f12b5a1f60fc66842d8bb77ef54ded1db7a5c`, branch `main`.
Scope: Android Emulator, iOS Simulator, Chrome (desktop and narrow widget
viewport), and Firebase Emulator Suite. See the [46-area matrix](stroyka_master_qa_matrix.md)
and [runner instructions](stroyka_automated_testing.md).

## Isolation

Native debug QA applications use a separate `.qa` ID and initialize Auth,
Firestore, Functions and Storage only for `demo-stroyka-qa`. Android checks
the compiled APK for Firebase resources and emulator HTTP access. iOS strips
production Firebase and OAuth configuration from the Simulator copy before
installing it; its separate Keychain identity is linked only in the QA build.
The Android runtime uses `10.0.2.2`; iOS and Chrome use loopback. Native
launch fails before mounting the test UI if the emulator probes or project
checks fail. Authenticated SDK calls and server-only reads are runtime
evidence for Firebase routing. This is not an OS-wide packet capture.
Functions are allowlisted, cloud credentials are stripped from the child
environment, and external AI and billing behavior is tested only with mocks.

## Scenario inventory

| Case | Role and clients | Evidence / boundary |
| --- | --- | --- |
| QA01 registration, three unique cases | Worker, Employer and Provider; Chrome desktop | Creates accounts through the application registration UI. Worker/Employer stop at legal onboarding, with draft persistence checked from a new sign-in. Provider reaches its private workspace. Neither real delivery nor full Worker/Employer onboarding is established. |
| QA01 responsive sign-in, one unique case | Provider; Chrome at 390, 430, 768 and 1440 px | Authenticated workspace and owner document after sign-in. Four viewport executions, not four different user journeys. |
| QA02-N01 | Provider; Android and iOS | PASS: sign in through the native UI, reach the real workspace and verify the owner document by server read. Two platforms, one unique journey. |
| QA02-W01 | Worker; Chrome desktop | PASS: add calendar entry, reject a blank title, read Firestore after logout/login, deny a second Worker, remount the calendar. |
| QA02-W03 | Provider; Chrome desktop | PASS: request password reset in the application UI, consume the Auth emulator's out-of-band code, reject the old password and sign in with the new one. External email delivery is not exercised. |
| QA02-X01 | Provider; Chrome desktop, Android, iOS | PASS: edit and save a private workspace draft on Web, see the persisted record in native sessions. This is not catalogue publication or discovery. |
| QA02-X02 | Worker; Chrome desktop, Android, iOS | PASS: Chrome creates, Android opens, iOS edits, and a new Chrome run verifies the new title with no duplicate. An SDK-authenticated Worker mounts the real calendar screen; this case does not exercise Worker navigation to that screen. |
| QA02-X03 | Worker, Employer, unrelated Worker; Android, iOS, Chrome desktop | PASS: Worker sends on Android, Employer opens and replies on iOS, new Chrome session shows both, and an unrelated Worker is denied message-body reads. Verifies sender, Firestore timestamp and reply metadata. Does not exercise attachments, pagination or durable unread counts. |

Six new unique E2E scenarios passed and four inherited unique smoke journeys passed.
The [matrix](stroyka_master_qa_matrix.md) distinguishes this inventory from
feature coverage. SDK probes, direct Rules tests and repeat platforms or
viewports are not counted as additional E2E journeys.

## Regression evidence

| Suite | Result | Time |
| --- | --- | ---: |
| Flutter VM | 475 passed; 11 emulator-only cases skipped by design | 22.0 s |
| Chrome widget | 179 passed; overlaps the Flutter regression inventory | 73.7 s |
| Node, Firestore Rules, Storage Rules | 119 passed | 22.4 s total; 19.1 s test execution |
| Android Provider UI | PASS | 11.6 s incremental build; 11.4 s UI run |
| iOS Provider UI standalone | PASS | 17.5 s incremental build after 7.0 s Flutter config; 6.4 s UI run |
| Cross-platform local suite | PASS: calendar handoff, Provider draft and text chat | 110.8 s total; Chrome write 21.5 s, Android build 11.2 s and UI 14.0 s, iOS build 13.3 s and UI 10.4 s, Chrome readback 16.3 s |
| Chrome Web E2E | PASS: 9 executions | 45.2 s total; 30.4 s for the Chrome test command |

Cross-platform evidence: `build/qa/2026-12-12T14-49-43-864Z-31241/cross-detail.{json,md}`.
The runner writes ignored `build/qa/<run>/report.{json,md}`, suite details
and local CLI/Firebase/app logs. The first failing iOS password attempt was
captured as `build/qa/2026-12-12T14-25-54-779Z-17189/ios-provider-failure.png`.
The SDK probe then reproduced `keychain-error`. Linking the simulator
entitlements fixed the local QA artifact. An ad-hoc signature with
post-build entitlements was rejected by Simulator and is not used.
Other QA fixes include selecting a Gradle-compatible JDK, waiting for
asynchronous widget transitions and requiring positive native test proof
instead of relying on CLI process exit alone. The first combined run also
found a collision between generated emulator configs; each suite now has
its own config directory within the report.

## Remaining coverage

| Requested cross-platform journey | Assessment |
| --- | --- |
| A: employment vacancy, application, offer, assignment and capacity | NOT TESTED through clients. Local backend/Rules and widget tests are partial evidence only. |
| B: two-way text messaging and retained conversation | PASS for Android send, iOS reply and a new Chrome session reading both, QA02-X03. Broader chat coverage is PARTIAL. |
| C: mobile photo upload, Web pagination and retained image | NOT TESTED through independent clients. |
| D: Web/Android/iOS calendar synchronization | PASS for the requested create/read/edit/read path, QA02-X02. Does not cover delete, reminders, DST or assignment scheduling. |
| E: Provider publication, discovery, review, admin moderation and rating | PARTIAL: only workspace draft persistence is exercised across clients by QA02-X01. |

Before a release, verify physical social auth/biometrics, microphone,
camera/gallery, device calendar, notifications, attachment interruption
and background/resume on both platforms. Expand E2E to cover complete role
registration, employment, chat, Services directory/reviews/moderation and
billing lifecycle with mocks. Neither production nor staging was deployed
or used for tests. No store release, Blaze activation, paid cloud resources,
paid API requests or real payments. Additional infrastructure cost: GBP 0.
QA 03 acceptance is not established by this run.

### Chat privacy finding

Source audit: the parent chat document permits non-provider authenticated
readers without a participant check. That document contains a last-message
preview; message bodies in the subcollection have a separate participant
check. Review and restrict parent-document reads with the corresponding
participant-scoped list queries and legacy document migration. The audit
did not query live data or change deployed or tracked Rules. See Firebase's
[secure queries guidance](https://firebase.google.com/docs/firestore/security/rules-query).
