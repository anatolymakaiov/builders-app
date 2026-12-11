# STROYKA security remediation

Audit date: 2026-12-11. Starting commit: `35e20a078a0b5ee058a0199308d7a3e1ad5bcc85`.
Scope: the canonical repository, local builds and the `demo-stroyka-services`
emulators. No production resources, release channels, feature flags, credentials,
or payment state were changed.

## Advisory and SDK decisions

Sources: [Firebase eMudhra guidance](https://firebase.google.com/support/guides/compromised-emudhra-intermediate-ca),
[FlutterFire release notes](https://firebase.google.com/support/release-notes/flutter),
[Dart GHSA-frr6-h895-5pxp](https://github.com/dart-lang/sdk/security/advisories/GHSA-frr6-h895-5pxp),
[Flutter 3.47.9](https://github.com/flutter/flutter/releases/tag/3.47.9),
[Firebase Admin 14.6.0](https://github.com/firebase/firebase-admin-node/releases/tag/v14.6.0),
[Firebase Functions 7.4.0](https://github.com/firebase/firebase-functions/releases/tag/v7.4.0), and
[Node 24.24.0 security release](https://nodejs.org/en/blog/release/v24.24.0).

| Component | Baseline | Resolved |
| --- | --- | --- |
| Flutter / Dart | 3.41.3 / 3.11.1 | Official tag 3.47.9 (`c197ca5199e`), engine `89c39edfdfae2949f6806e4a315c0c08522238b7`, Dart 3.13.7 |
| `cloud_firestore` / `firebase_core` | 5.6.12 / 3.15.2 | 6.10.1 / 4.15.1 |
| `firebase_auth` / `firebase_storage` | 5.7.0 / 12.4.10 | 6.7.0 / 13.6.0 |
| `firebase_messaging` / `cloud_functions` | 15.2.10 / 5.6.2 | 16.7.0 / 6.5.0 |
| Apple Firebase pod and Firestore | 11.15.0 | Firebase pod 12.19.3; FirebaseFirestore and FirebaseFirestoreInternal 12.19.3; Auth, Functions, Messaging and Storage 12.19.0 |
| Android Firebase BoM | 33.16.0: Firestore 25.1.4, Auth 23.2.1, Functions 21.2.1, Messaging 24.1.2, Storage 21.0.2 | 34.19.0: Gradle selects Firestore 26.6.0, Auth 24.2.0, Functions 22.1.1, Messaging 25.1.3, Storage 22.0.2 |
| FlutterFire Web Firebase JS | 11.9.1 | 12.19.0 |
| Local Node / npm | 22.23.2 / 10.9.8 | 24.24.0 / 11.21.3 for validation; deployed runtime is still configured as `nodejs24` |
| `firebase-admin` / `firebase-functions` | 13.7.0 / 7.2.2 | 14.6.0 / 7.4.0 |
| `@firebase/rules-unit-testing` | 5.0.2 | 6.0.0; emulator Firebase JS 13.5.0 (not the Flutter client) |
| CocoaPods / Firebase CLI | 1.16.2 / 15.11.0 | Unchanged |
| Android Gradle / AGP / Kotlin / Google Services | 8.14.0 / 8.11.1 / 2.2.20 / 4.3.15 | Unchanged |

Android requires the Flutter/Dart TLS fix in the rebuilt APK; OS updates
alone are not enough. No Firebase App Distribution Gradle plugin is applied.
iOS uses Apple's trust policy for `dart:io`, but Firestore additionally needs
its independent native patch. The official 6.10.1/12.19.3 backport keeps the
working CocoaPods/iOS 15 integration; `cloud_firestore` 7.1.0 is Firebase's
recommended alternative on the newer Apple SDK branch. Flutter is explicitly
configured to retain CocoaPods; iOS startup, signing, and Firebase settings
are unchanged. For Desktop and Portrait Web, TLS validation is managed by the
browser/OS trust store, not the Flutter native TLS engine. Use a supported,
updated browser. No direct App Check plugin was enabled or changed.

The existing Android Kotlin and AGP DSL remain in use. The Facebook plugin's
Java target is aligned with Flutter's Kotlin target only for that plugin. The
Flutter update exposed ink painted behind opaque backgrounds in three widgets;
a transparent `Material` preserves their layout and makes the ink visible.

## Node findings and remediation

| Lockfile audit | Critical | High | Moderate | Low | Total |
| --- | ---: | ---: | ---: | ---: | ---: |
| Initial, production only | 3 | 7 | 11 | 1 | 22 |
| Initial, production and development | 4 | 17 | 32 | 2 | 55 |
| Final, production only | 0 | 0 | 0 | 0 | 0 |
| Final, production and development | 0 | 0 | 0 | 0 | 0 |

Counts are npm package findings, not distinct CVEs. Current registry results
differ from the historical Services Phase 07 counts. `npm ci` installed the
committed lock without overrides or forced fixes. An intermediate compatible
Admin 13 resolution eliminated the critical/high rows, but left eight
moderate findings rooted in older Google Cloud transports and UUID. The
supported Admin 14 tree upgrades Firestore to 9.4.1 and Storage to 8.4.0 and
removes those affected paths. Functions 7.4.0 declares Admin 14 support and
uses Express 5 (resolved 5.3.0). Admin's modular API replaces the former
namespaced calls, including test fixtures and operator scripts. The unused
`firebase-functions-test`/Jest dependency had no application or test imports
and did not declare Admin 14 compatibility; only the unused dependency was
removed. No authentication, webhook or billing semantics were changed.

| Production path (all transitive) | Installed before; npm affected range | Action / resolved | Context |
| --- | --- | --- | --- |
| Admin -> `@fastify/busboy` | 3.2.0; <=3.2.1 | 3.2.7 | STROYKA uses JSON, not a public multipart upload parser. |
| Admin -> Firestore -> google-gax -> `@grpc/grpc-js` | 1.14.3; 1.14.0–1.14.4 | 1.14.7 | Client transport talks to Firebase, not a public STROYKA gRPC server. |
| Functions -> Express -> `body-parser` | 1.20.4; <=1.20.8 | 2.4.0 | Runtime HTTP parsing is relevant even though STROYKA does not define arbitrary form parsers. |
| Admin -> Google Cloud -> fast-xml-parser -> `fast-xml-builder` | 1.1.4; <=1.1.6 | 1.3.2 | No public arbitrary XML endpoint. |
| Admin -> Google Cloud -> teeny-request / request types -> `form-data` | 2.5.5; <2.5.6 | Removed by supported SDK update; fixed 2.5.6 | No untrusted multipart writer exposed by the app. |
| Admin -> `node-forge` | 1.3.3; <=1.4.3 | Removed by Admin 14; 1.4.4 available | Managed credentials; endpoints do not parse user-supplied certificate chains or keys. |
| Functions -> Express -> `path-to-regexp` | 0.1.12; <0.1.13 | 8.4.2 via Express 5 | HTTP routing is relevant; app does not register user-supplied route patterns. |
| Functions or Admin Firestore/gRPC -> `protobufjs` | 7.5.4; <=7.6.5 | 7.6.6 | Uses SDK-provided schemas; no user-supplied protobuf descriptors. |
| Functions -> Express -> `proxy-addr` | 2.0.7; 1.1.0–2.0.7 | 2.0.8 | HTTP/proxy dependency; authorization uses Firebase identity, not forwarded IP. |
| Admin -> Database compat -> faye-websocket -> `websocket-driver` | 0.7.4; <=0.8.2 | 0.8.3 | No STROYKA WebSocket server using this library. |

Development-only additions: Rules Unit Testing 5.0.2 -> Firebase JS 12.19.0
-> `@firebase/firestore` 4.17.2 / compat 0.4.14 -> gRPC 1.9.16 and `re2js`
2.8.6 are replaced by the clean 6.0.0/13.5.0/4.21.0/0.4.19/1.14.7/2.11.0
tree. The unused test helper and Jest branches also removed affected
`brace-expansion` 1.1.12/2.0.2, `browserslist` 4.28.1, `cross-spawn` 7.0.6,
`js-yaml` 3.14.2, `lodash` 4.17.23 and `picomatch` 2.3.1/4.0.3. They did not
ship with Functions but could affect local and CI jobs. The appendix records
individual advisory IDs and affected ranges. An audit is not proof of exploit
reachability or evidence of exploitation.

## Verification and rollout

- Firebase Secrets bindings remain on the server. Project Firebase API keys
  and OAuth client identifiers are client configuration, not OpenAI, GoCardless
  or administrator credentials. Inspect source and final build files by
  path/count only. No production secret values or Firestore documents were read.
- `flutter gen-l10n`, `flutter analyze --no-pub`, `flutter test --no-pub
  --reporter expanded`, `git diff --check`: clean analysis and 475 passing
  Flutter tests. `flutter test --no-pub --platform chrome --reporter expanded`
  passed 179 tests and covers `test/web*_test.dart`,
  `test/portrait_web_auth_test.dart`, Admin directory/operations and the four
  Services provider/directory/review/billing widget suites.
- `firebase emulators:exec --project demo-stroyka-services --only
  firestore,storage 'node --test --test-timeout=60000 --test-concurrency=1
  functions/test/*.test.js'`; unchanged rules, 118 passed. Coverage includes
  account-role boundaries, review/public projections, billing, assignment and
  capacity, invitations, and AI parser/audio contracts with local fixtures.
  A separate demo Functions Emulator run discovered all exports, including both
  voice/draft handlers and both GoCardless webhooks, without invoking them.
- `flutter build apk --debug --no-pub -t lib/main.dart`, then `--release`;
  `flutter build web -t lib/main_web.dart --release --no-pub`; iOS Debug arm64
  simulator and unsigned Release archive via `xcodebuild` with existing Pods.
  Android debug and release arm64 `libflutter.so` both report Dart 3.13.7 and
  engine revision `89c39edf...`; ELF Build IDs match the official Gradle
  engine jars (`2f7ac674404a671ac443c53d103919fb890fbedf` and
  `5c0a941bda2b55bfb68e94a27d703b0b75a24c0c`). `apksigner verify` passed
  for the local release APK. Both iOS outputs are arm64 and contain
  FirebaseFirestore, FirebaseFirestoreInternal and FirebaseCore 12.19.3,
  verified in the embedded framework plists; the app minimum remains iOS 15.0.
  Web JS release built; its Wasm compatibility
  warnings are unchanged in scope and no Wasm build is required.
- For reproducibility use the pinned Flutter tag, committed lockfiles and
  `npm ci`. Run both `npm audit --json` and `npm audit --omit=dev --json` under
  Node 24. Raw audit JSON is in ignored `build/security-npm-{before,after}-{all,production}.json`.
  Confirm the provider-managed Node patch level independently at rollout.
- Stage with flags off first. Verify fresh signed install and upgrade on Android
  and iOS, including verification/auth providers, push/cold startup and actual
  voice; then validate authenticated Desktop/Portrait, provider/admin flows and
  isolated GoCardless Sandbox and signed webhooks. Follow the separate
  [Services checklist](stroyka_services_release_checklist.md) for an approved
  deployment. Rebuilding/pushing does not patch apps already installed.
- Roll forward to another patched artifact if a release regresses. If rollback
  would restore affected binaries, stop rollout or disable the affected feature
  and ship a patched replacement. Preserve offers, assignments, subscriptions,
  webhook history and Firebase data. Do not restore an affected SDK/lock silently.
- Follow up on [CocoaPods retirement](https://firebase.google.com/docs/ios/cocoapods-deprecation)
  and Flutter's Gradle/Kotlin deprecation warnings as independent migrations.
  No live services, payment credentials or physical devices were exercised.

The pre-existing `ios/Podfile.lock` was retained byte-for-byte in the ignored
`build/security-podfile-before.lock` before resolution. The resolved lock
retains its SDK registrations for Google/Facebook sign-in, file picker,
secure storage and Cloud Functions while updating the necessary Firebase
versions. The project's unrelated Android/iOS configuration changes remain
unstaged and byte-identical. No rules or indexes were changed.

## High and critical advisory detail

Package-level rows inherited from a dependency (such as Rules Unit Testing
and Firebase JS) are mapped to the underlying advisories here, not counted
as separate CVEs. Production and test paths and the actual fixed resolutions
are described above. For removed dev-only paths no replacement version is
required; the upper bound of each advisory identifies its former branch.

| Package | Severity | Affected branch from the audit | Advisory |
| --- | --- | --- | --- |
| `@fastify/busboy` | high | `>=3.1.0 <3.2.1` | [GHSA-xjh9-v7x6-24jw](https://github.com/advisories/GHSA-xjh9-v7x6-24jw) |
| `@fastify/busboy` | high | `>=1.0.0 <3.2.1` | [GHSA-x8mw-p69m-v3mx](https://github.com/advisories/GHSA-x8mw-p69m-v3mx) |
| `@grpc/grpc-js` | high | `>=1.14.0 <1.14.4` | [GHSA-5375-pq7m-f5r2](https://github.com/advisories/GHSA-5375-pq7m-f5r2) |
| `@grpc/grpc-js` | high | `>=1.14.0 <1.14.4` | [GHSA-99f4-grh7-6pcq](https://github.com/advisories/GHSA-99f4-grh7-6pcq) |
| `@grpc/grpc-js` | high | `>=1.14.0 <1.14.5` | [GHSA-m9gg-hp2v-232j](https://github.com/advisories/GHSA-m9gg-hp2v-232j) |
| `@grpc/grpc-js` | high | `<1.13.6` | [GHSA-m9gg-hp2v-232j](https://github.com/advisories/GHSA-m9gg-hp2v-232j) |
| `body-parser` | high | `<1.20.9` | [GHSA-27r3-jxmh-p828](https://github.com/advisories/GHSA-27r3-jxmh-p828) |
| `brace-expansion` | high | `>=2.0.0 <2.1.2` | [GHSA-3jxr-9vmj-r5cp](https://github.com/advisories/GHSA-3jxr-9vmj-r5cp) |
| `brace-expansion` | high | `<1.1.16` | [GHSA-3jxr-9vmj-r5cp](https://github.com/advisories/GHSA-3jxr-9vmj-r5cp) |
| `brace-expansion` | high | `<1.1.17` | [GHSA-mh99-v99m-4gvg](https://github.com/advisories/GHSA-mh99-v99m-4gvg) |
| `brace-expansion` | high | `>=2.0.0 <2.1.3` | [GHSA-mh99-v99m-4gvg](https://github.com/advisories/GHSA-mh99-v99m-4gvg) |
| `brace-expansion` | high | `>=2.0.0 <2.1.4` | [GHSA-rgw5-rvv9-x895](https://github.com/advisories/GHSA-rgw5-rvv9-x895) |
| `brace-expansion` | high | `<1.1.18` | [GHSA-rgw5-rvv9-x895](https://github.com/advisories/GHSA-rgw5-rvv9-x895) |
| `brace-expansion` | high | `<1.1.20` | [GHSA-qhr7-859c-m2p7](https://github.com/advisories/GHSA-qhr7-859c-m2p7) |
| `brace-expansion` | high | `>=2.0.0 <2.1.6` | [GHSA-qhr7-859c-m2p7](https://github.com/advisories/GHSA-qhr7-859c-m2p7) |
| `brace-expansion` | high | `<1.1.19` | [GHSA-6j4f-fj2g-mc7p](https://github.com/advisories/GHSA-6j4f-fj2g-mc7p) |
| `brace-expansion` | high | `>=2.0.0 <2.1.5` | [GHSA-6j4f-fj2g-mc7p](https://github.com/advisories/GHSA-6j4f-fj2g-mc7p) |
| `browserslist` | high | `<=4.28.6` | [GHSA-c83g-rgw3-j3cx](https://github.com/advisories/GHSA-c83g-rgw3-j3cx) |
| `browserslist` | high | `<=4.28.6` | [GHSA-73wf-gq98-2v4g](https://github.com/advisories/GHSA-73wf-gq98-2v4g) |
| `cross-spawn` | critical | `>=7.0.0 <7.1.0` | [GHSA-ghv9-86vm-4v8m](https://github.com/advisories/GHSA-ghv9-86vm-4v8m) |
| `cross-spawn` | high | `>=7.0.4 <7.1.0` | [GHSA-m6qr-m48x-3xhh](https://github.com/advisories/GHSA-m6qr-m48x-3xhh) |
| `cross-spawn` | high | `>=7.0.0 <7.1.1` | [GHSA-w3gc-668g-rf8f](https://github.com/advisories/GHSA-w3gc-668g-rf8f) |
| `fast-xml-builder` | high | `<=1.1.6` | [GHSA-5wm8-gmm8-39j9](https://github.com/advisories/GHSA-5wm8-gmm8-39j9) |
| `form-data` | high | `<2.5.6` | [GHSA-hmw2-7cc7-3qxx](https://github.com/advisories/GHSA-hmw2-7cc7-3qxx) |
| `js-yaml` | high | `>=3.0.0 <3.15.0` | [GHSA-52cp-r559-cp3m](https://github.com/advisories/GHSA-52cp-r559-cp3m) |
| `js-yaml` | high | `>=3.0.0 <3.15.1` | [GHSA-5p4m-2wfm-xmqj](https://github.com/advisories/GHSA-5p4m-2wfm-xmqj) |
| `js-yaml` | high | `>=3.0.0 <3.15.2` | [GHSA-2883-xcg3-v3hh](https://github.com/advisories/GHSA-2883-xcg3-v3hh) |
| `lodash` | high | `>=4.0.0 <=4.17.23` | [GHSA-r5fr-rjxr-66jc](https://github.com/advisories/GHSA-r5fr-rjxr-66jc) |
| `node-forge` | high | `<=1.3.3` | [GHSA-2328-f5f3-gj25](https://github.com/advisories/GHSA-2328-f5f3-gj25) |
| `node-forge` | high | `<1.4.0` | [GHSA-q67f-28xg-22rw](https://github.com/advisories/GHSA-q67f-28xg-22rw) |
| `node-forge` | high | `<1.4.0` | [GHSA-5m6q-g25r-mvwx](https://github.com/advisories/GHSA-5m6q-g25r-mvwx) |
| `node-forge` | high | `<1.4.0` | [GHSA-ppp5-5v6c-4jwp](https://github.com/advisories/GHSA-ppp5-5v6c-4jwp) |
| `node-forge` | high | `<=1.4.0` | [GHSA-7wch-p9px-956x](https://github.com/advisories/GHSA-7wch-p9px-956x) |
| `node-forge` | high | `<=1.4.0` | [GHSA-jc66-7q78-782g](https://github.com/advisories/GHSA-jc66-7q78-782g) |
| `node-forge` | high | `<=1.4.0` | [GHSA-8hrf-8g6f-7xwp](https://github.com/advisories/GHSA-8hrf-8g6f-7xwp) |
| `node-forge` | high | `<=1.4.0` | [GHSA-hqq3-7jhf-c5jx](https://github.com/advisories/GHSA-hqq3-7jhf-c5jx) |
| `node-forge` | high | `<=1.4.0` | [GHSA-5x38-2vff-x55p](https://github.com/advisories/GHSA-5x38-2vff-x55p) |
| `node-forge` | high | `<=1.4.0` | [GHSA-6qrw-m8cv-hcxf](https://github.com/advisories/GHSA-6qrw-m8cv-hcxf) |
| `node-forge` | high | `<=1.4.0` | [GHSA-2g46-22mc-6gwp](https://github.com/advisories/GHSA-2g46-22mc-6gwp) |
| `node-forge` | high | `<=1.4.0` | [GHSA-rhr8-3pm8-cq29](https://github.com/advisories/GHSA-rhr8-3pm8-cq29) |
| `path-to-regexp` | high | `<0.1.13` | [GHSA-37ch-88jc-xwx2](https://github.com/advisories/GHSA-37ch-88jc-xwx2) |
| `picomatch` | high | `<2.3.2` | [GHSA-c2c7-rcm5-vvqj](https://github.com/advisories/GHSA-c2c7-rcm5-vvqj) |
| `picomatch` | high | `>=4.0.0 <4.0.4` | [GHSA-c2c7-rcm5-vvqj](https://github.com/advisories/GHSA-c2c7-rcm5-vvqj) |
| `protobufjs` | high | `<=7.5.5` | [GHSA-66ff-xgx4-vchm](https://github.com/advisories/GHSA-66ff-xgx4-vchm) |
| `protobufjs` | high | `<=7.5.5` | [GHSA-75px-5xx7-5xc7](https://github.com/advisories/GHSA-75px-5xx7-5xc7) |
| `protobufjs` | high | `<=7.5.5` | [GHSA-jvwf-75h9-cwgg](https://github.com/advisories/GHSA-jvwf-75h9-cwgg) |
| `protobufjs` | high | `<=7.5.5` | [GHSA-685m-2w69-288q](https://github.com/advisories/GHSA-685m-2w69-288q) |
| `protobufjs` | high | `<=7.6.0` | [GHSA-wcpc-wj8m-hjx6](https://github.com/advisories/GHSA-wcpc-wj8m-hjx6) |
| `protobufjs` | critical | `>=7.0.0 <7.5.5` | [GHSA-xq3m-2v4x-88gg](https://github.com/advisories/GHSA-xq3m-2v4x-88gg) |
| `proxy-addr` | critical | `>=1.1.0 <2.0.8` | [GHSA-jqcg-44mw-7w3h](https://github.com/advisories/GHSA-jqcg-44mw-7w3h) |
| `re2js` | high | `>=2.2.0 <2.8.7` | [GHSA-gg6h-894w-4m9c](https://github.com/advisories/GHSA-gg6h-894w-4m9c) |
| `websocket-driver` | critical | `<0.7.5` | [GHSA-xv26-6w52-cph6](https://github.com/advisories/GHSA-xv26-6w52-cph6) |
| `websocket-driver` | high | `<0.8.0` | [GHSA-c4gv-fww2-jp3r](https://github.com/advisories/GHSA-c4gv-fww2-jp3r) |
| `websocket-driver` | critical | `<0.8.0` | [GHSA-v36f-rjg3-3v46](https://github.com/advisories/GHSA-v36f-rjg3-3v46) |
| `websocket-driver` | high | `<0.8.0` | [GHSA-9g4r-f5gq-qjrr](https://github.com/advisories/GHSA-9g4r-f5gq-qjrr) |
| `websocket-driver` | high | `<0.8.1` | [GHSA-7487-9gcw-9w8w](https://github.com/advisories/GHSA-7487-9gcw-9w8w) |
| `websocket-driver` | high | `<0.8.1` | [GHSA-v674-7268-hvqh](https://github.com/advisories/GHSA-v674-7268-hvqh) |
| `websocket-driver` | high | `<0.8.2` | [GHSA-j7r2-xppq-m353](https://github.com/advisories/GHSA-j7r2-xppq-m353) |
| `websocket-driver` | high | `<0.8.3` | [GHSA-mxfr-rg9v-vp3c](https://github.com/advisories/GHSA-mxfr-rg9v-vp3c) |
| `websocket-driver` | high | `<0.8.3` | [GHSA-pgmr-8h6h-x8vv](https://github.com/advisories/GHSA-pgmr-8h6h-x8vv) |
