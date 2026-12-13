# STROYKA integrated tester release

Baseline: `2778a7cf381873bd5d1f613f38eebc20756db40f`. Repository:
`anatolymakaiov/builders-app`, `main`. Production: `builder-jobs-app`.
Staging: `stroyka-staging`; no staging changes. Publication is partial.

### Automatic catalogue access (13 December 2026)

The 36 Services callables were updated. Production now enables catalogue and
directory for eligible signed-in Worker/Employer accounts without UID grants.
Guest catalogue, registration and Admin calls were denied. Provider onboarding
and Sandbox billing are still off. The higher-risk rules package needed for
universal Provider onboarding did not pass deployment review; deployed Rules
and chat behaviour were not changed in this phase. Retain the email-verification
gate and test its new client path before enabling onboarding. This does not
assign paid or test entitlements, publish provider data, or change Employer Billing.

The catalogue-first native UI and Provider email-verification step are source
changes for the next iOS/Android build, not part of the installed Build 21.

## Verified production rollout (12 December 2026)

### Closed Services pilot (13 December 2026)

Three verified existing accounts (Worker, Employer and Admin) are allowlisted.
Worker and Employer can open Services from Profile; Admin can use **Services
Management** in the Admin Command Center. The pilot enables catalogue,
directory and supporting review/statistics/administration callables, with the
usual role, publication and entitlement checks. No Provider or test plan has
been assigned. Use a separate email-verified Provider account with no
employment profile and approve its UID for registration before granting a
dated `testing` entitlement for Basic, Professional or Featured.

Public feature flags and Sandbox payments remain off. The pilot is checked
after UID authorization on the server. The limited production Rules releases
are Firestore `2f960f89-bc31-4956-84a9-0569b60e3ffb` and Storage
`cb1452a1-87c8-473d-ac98-19f534efc1ce`. They modify only Services access;
the legacy chat rules remain pending cutover. Thirty-seven scoped Functions
were released, including the entitlement index trigger (no production retry).
The checks covered local allowed/denied cases and denied unauthenticated
production catalogue, directory and registration calls. The three accounts'
actual screens still need manual validation.

| Component | Observed result |
| --- | --- |
| Hosting | Production version `86f66cc63502bbc6`, release `1797104847076000`. Both domains returned HTTP 200 and JavaScript SHA-256 `f29ec8239707f53b82adbb96bfa8ba061ffd788a78cdd3053fe4df2045b8b191`, matching the local release built from `dda6d3577b0f000162d49582eef33dd690bf53ac`. The authenticated Employer Jobs page rendered on desktop (1440 x 900) and portrait (390 x 844); no browser console errors were captured. Other roles were not production-smoked. |
| Android | `1.0.0 (21)` is active and marked **Available to internal testers** in Play Console. [Join Internal Testing](https://play.google.com/apps/internaltest/4701366047915081385) from an invited Google account, then update without uninstalling. Production showed the app did not have access to that track; neither Production nor Closed Testing was changed. |
| iOS | Production `1.0.0 (21)` archived from `e25a5cf79dfc526449d027fdeab61e2fbb8af5a5`, verified, signed for distribution by Xcode during export, and uploaded successfully as **TestFlight Internal Only** (20:29 London). App Store Connect Build Uploads confirmed **Processing**. Tester availability is not yet confirmed. No public submission. |
| Firestore indexes | Explicit index deployment completed. Production reported 54 `READY`, including all five chat indexes and both `participants` composite indexes. No rules were deployed. |
| Chat membership | Projected dry-run (membership fields only): 18 scanned, 18 queryable, 0 to normalize, 0 ambiguous. No chats or files were written or deleted. No previews, messages, media URLs, or account/document IDs were returned to the operator. |
| Functions | 45 selected functions are `ACTIVE` on `nodejs24`; the Services Sandbox exports are staging-only and no Sandbox functions are deployed to production. `syncServiceDirectoryEntitlement` was withheld: deployment requires an explicit retry-policy acknowledgment. Employer Billing, its secrets and mandates were not modified. |
| Services | Guarded import inserted 391 records (3 roots, 25 subcategories, 363 entries). Re-run found 391 unchanged. Temporary import marker cleared; catalogue, provider onboarding, directory, proposals, tester access and Sandbox billing flags remain off. No tester grants or test entitlements were assigned. |

Production revision samples: `getwebcompatibleimage-00004-haw`,
`interpretaskstroyka-00004-nah`, `transcribeaskstroykavoice-00005-wum`,
`transcribeemployervacancyvoice-00002-lac`,
`createacceptedworkassignments-00003-lij`,
`syncpublicserviceproviderprofile-00001-mox`. No AI inference or live payment
was required to verify revision health.

## Release gate

A metadata-only read of the active production Firestore rules confirmed that
chat documents permit authenticated reads without a participant check.
No production chat or customer records were read. The candidate restricts
chat documents, previews and message reads to participants or operational
admins and protects chat media in SDK access and the Web image converter.
The local regression covers direct/team/legacy reads, participant list queries,
ordinary-account denials and attachment/voice permissions.

The legacy Mobile client (confirmed prior Android Internal Testing Build 20,
and the iOS candidate's predecessor, Build 19) subscribes to all chats and
queries unread chats without proving participant access. Other installed
versions and public iOS distribution are not verified. Turning on strict
rules against those clients would break lists and unread badge counts;
an authorized direct conversation may still work. Firebase evaluates the
potential result set of each query; it does not filter results for the client.
Internal Play confirms build 21 is available, not that active testers have
installed it. Upgrade all active Android and iOS testers to build 21 or newer
and verify existing chats and historical media on each platform before the
rules cutover. Tester grants and test entitlements are deferred by the owner.
Map-only legacy membership can still authorize an individual read but may need
admin normalization before it appears in a participant array query. A Storage
rules update does not invalidate old download links; those need a controlled
revocation/migration after compatible client retrieval is verified.
References: [secure Firestore queries](https://firebase.google.com/docs/firestore/security/rules-query)
and [Firebase Storage download URLs](https://firebase.google.com/docs/reference/android/com/google/firebase/storage/StorageReference).

Before publishing strict chat rules:

1. Inventory supported installed versions and legacy membership formats using
   approved production operations; collect aggregate counts only. Keep current
   rule release metadata and prepare a non-destructive migration.
2. Verify the production candidate on signed devices, including chat list,
   team chat creation, unread, notifications, pagination and old attachments.
   Approve a compatibility rollout and require or verify adoption before the
   rules cutover. Internal Testing and TestFlight do not update public users.
3. Prepare the two participant-scoped team query indexes and wait for readiness.
   Deploy the reviewed media converter along with the chat privacy rollout.
   Do not rotate existing chat download tokens until authorized retrieval
   of old media is verified; do not delete any chat data or files.
4. Verify unrelated users cannot read previews/messages/attachments with
   synthetic accounts. Do not query private production conversations.

Run the membership audit with an explicitly authorized Firestore operator
credential: `node functions/chat_membership_audit.js builder-jobs-app --dry-run`.
It projects only fields that already establish membership. Apply requires
the same project's explicit authorization and a reviewed positive change
count. It preserves the original maps and uses an update-time precondition.
Ambiguous maps are never rewritten. The observed zero-write plan did not
require apply. No legacy download tokens were revoked. Verify authenticated
retrieval for historical photos, audio and files on each client before any
scoped token revocation; new SDK rules alone are not sufficient.

## Coordinated Firebase manifest

All production commands must specify `--project builder-jobs-app`. The status
above takes precedence over the remaining plans. Do not run a generic deploy.

| Component | Scope |
| --- | --- |
| Indexes | Add the candidate participant/team indexes plus missing Services catalogue, geo, review, grants and moderation indexes; compare with deployed indexes and preserve all other indexes and TTL policies. |
| Rules | Apply the reviewed Firestore and Storage changes in the compatibility cutover. Keep previous release references and backout criteria. The existing Firestore preview rule is not a safe long-term rollback. |
| Provider workspace and media | `serviceProviderRegistrationAvailable`, `beginServiceProviderRegistration`, `getServiceProviderWorkspace`, `saveServiceProviderWorkspace`, `listServiceProviderMedia`, `readServiceProviderMedia`, `addServiceProviderMedia`, `removeServiceProviderMedia`. |
| Catalogue | `browseServiceTaxonomy`, `getServiceTaxonomyEntry`, `proposeServiceTaxonomyEntry`, `reviewServiceTaxonomyProposal`, `putServiceTaxonomyEntry`, `manageOwnServiceProposals`. |
| Directory/projections | `serviceDirectoryAvailable`, `findServiceDirectoryLocalities`, `searchServiceDirectory`, `getServiceDirectoryProfile`, `getServiceDirectoryImage`, `reportServiceDirectoryProvider`, `syncPublicServiceProviderProfile`, `syncServiceProviderIdentity`, `syncServiceDirectoryEntitlement`. |
| Reviews/statistics | `listPublicServiceReviews`, `submitServiceReview`, `getOwnServiceReview`, `getServiceReviewNotice`, `listProviderServiceReviews`, `respondToServiceReview`, `reportServiceReview`, `listServiceReviewModeration`, `moderateServiceReview`, `getServiceProviderStatistics`, `recordServiceProviderContact`. |
| Services Admin/Billing | `readServiceManagement`, `updateServiceManagement`, `manageServiceProviderPhotos`, `getServiceProviderBilling`, `setServiceProviderBillingAdmin`. Exclude all Services Sandbox checkout and webhook functions. |
| Existing employment | Audit deployed revisions vs the current lock for `interpretAskStroyka`, `transcribeAskStroykaVoice`, `transcribeEmployerVacancyVoice`, `extractEmployerVacancyDraft`, `getWebCompatibleImage`, offer/assignment and reminder handlers and existing notification functions. Keep Employer Billing and GoCardless configuration unchanged. |
| Hosting | `build/web` from `lib/main_web.dart`, production FlutterFire configuration only. |

Production had 57 deployed Functions on `nodejs24`; this does not verify
the exact deployed npm dependency tree. The local package lock resolves
`firebase-admin 14.6.0` and `firebase-functions 7.4.0`; production npm audit
reported zero known vulnerabilities for that local tree.
Existing Ask STROYKA and Employer AI callable names are deployed; no paid
production inference was made and their user journeys were not retested.

## Services catalogue and controlled access

Production catalogue count before import: **0**. The checked-in catalogue
validated as 3 root categories, 25 subcategories, 363 entries (69
qualifications), 391 records total. Import only after the release gate is
approved. Use the existing named project, Admin SDK credentials with only the
needed access and the guarded seed command. Do not pass credentials on the CLI.

1. With `catalogueEnabled`, `providerOnboardingEnabled`, `publicDirectoryEnabled`
   and `sandboxBillingEnabled` all explicitly false, set
   `catalogueImportProjectId: "builder-jobs-app"` in the production
   `feature_flags/stroyka_services` document.
2. Run `STROYKA_CATALOGUE_IMPORT_APPROVAL=builder-jobs-app node functions/service_taxonomy_seed.js --production --project=builder-jobs-app --dry-run`.
   Review expected actions, then repeat with `--apply`, then repeat the dry run
   and verify counts. Remove the authorization marker after use. The importer
   preserves curated changes and unlisted records; it never deletes entries.
3. Once the updated gated Functions and rules are in place, set
   `testerAccessEnabled` and the required catalogue/onboarding/directory flags
   explicitly. Enable `catalogueProposalsEnabled` for proposal testing.
   Keep `sandboxBillingEnabled` false. Verify a non-allowlisted account cannot
   use any Services callable.
4. In Firebase Authentication, locate the approved Worker's, Employer's or
   Admin's UID. In the same project's Firestore, an authorized operator creates
   `service_tester_access/<uid>` with boolean `enabled: true`. For a new
   Provider, create a **separate** Auth account without an employment profile,
   have the owner verify the email through the normal Firebase flow, add
   `providerRegistration: true` to that UID's grant, and sign in with the
   updated client. Do not reuse an existing employment account, set user roles
   by hand or share credentials. Revoke access with `enabled: false`.
5. In **Admin Command Center → Services Management → Subscriptions**, select
   the Provider and grant a dated **test** entitlement for Basic (£19),
   Professional (£39) or Featured (£79). Use normal permissions. Compare
   directory listing, gallery/statistics and Sponsored placement with approved
   testers only. Do not create any payment, mandate, fake review or public
   vacancy. Identify owner test records and document cleanup separately.

## Installation and validation

- **Web:** [custom domain](https://www.stroyka.uk) and
  [Firebase URL](https://builder-jobs-app.web.app) serve the same release.
  Confirm Worker, Provider and Admin startup with approved accounts.
- **Android:** `1.0.0 (21)`, `com.makaiov.builderjob`, production connected.
  See the Play Console opt-in link above. Physical-device acceptance is pending.
- **iOS:** The Account Holder confirmed acceptance of the updated agreement.
  Xcode signed for distribution with the authorized team `89997TGG98` and
  uploaded build 21. Once processing and any export compliance are cleared,
  verify availability in **STROYKA Internal** and update STROYKA in TestFlight.
  Both current groups with that name are internal and already received build 19.
- The candidate retains the existing Worker, Employer, Provider and Admin code
  and en/ru/uk/pl locales. Feature flags, production accounts and real-device
  evidence govern actual availability. No new full QA cycle was started.

## Verified artifacts

Code SHA used for the Android bundle: `86174081764e1fbc3d9839b2b87760daef39c35b`.
iOS was archived at `e25a5cf79dfc526449d027fdeab61e2fbb8af5a5`. Web was rebuilt at
`dda6d3577b0f000162d49582eef33dd690bf53ac`; the Dart application source is
unchanged between these SHAs. Local native configuration was
preserved and deliberately excluded from the commit; the inspected artifacts
use the production Firebase project, not staging or emulator configuration.

| Target | Verified local result |
| --- | --- |
| Web | `build/web`, JavaScript release. Production project marker confirmed. |
| Android | `build/app/outputs/bundle/release/app-release.aab`, signed. Bundletool and JAR verification passed. Manifest: `com.makaiov.builderjob`, `1.0.0 (21)`; the arm64 Flutter binary reports Dart 3.13.7. SHA-256: `e46efb08f89a1d2a86b2cce6d23d243c1b701b52309176f7e4fd0fef3552b9e0`. |
| iOS | `build/ios/archive_build21/Runner.xcarchive`, production entry point `lib/main.dart`, archive development-signed and then re-signed by Xcode at export. App: `com.makaiov.builderjob`, `1.0.0 (21)`, team `89997TGG98`, Firebase `builder-jobs-app`, embedded Firestore 12.19.3. The Internal Only upload finished successfully. |

`flutter gen-l10n`, `flutter analyze` and `git diff --check` passed.
Flutter: 475 passed, 11 emulator-only cases skipped in the VM run. Backend
and Emulator Suite (Firestore/Storage): 123 passed.
The focused cross-platform suite passed with 4 Chrome cases, 5 Android
Emulator cases and 5 iOS Simulator cases, including chat history and calendar
readback. This is isolated synthetic QA, not an authenticated production chat
or historical attachment playback test.

Firestore/Storage rules and legacy tokens are unchanged in production.
Services payments are off, Employer Billing is unchanged, staging was not
changed or upgraded to Blaze, and neither public store track was published.
QA 02B/03 remain postponed.

## Build 22 follow-up

- Android `1.0.0 (22)` is published on Google Play Internal Testing. The
  signed AAB SHA-256 is
  `6b36ac6f67eca5c93031c898fa25022793b113cd5614654f1c033f22285f4c9d`.
- iOS `1.0.0 (22)` was signed and uploaded using the Internal Only export.
  Check the `STROYKA Internal` group in App Store Connect before assuming it
  is available to testers.
- The Web release from `lib/main_web.dart` is live on both Hosting domains.
  No native-specific UI was added to Web.
- Production Firestore ruleset `bcdf989a-54cc-41d2-b650-a8640ae9b7d5` and
  Storage ruleset `21c9246a-7e62-4f69-bb21-8d0e7561a6e6` preserve legacy
  chat access for employment clients while isolating Service Providers.
  These are compatibility releases, not the repository's separate chat
  cutover. Do not deploy the root rules as part of a routine Services release.
- Independent Provider registration is now enabled without a UID grant.
  Users must register a separate Provider account and verify their email to
  complete onboarding. The production callable advertises availability and
  rejects unauthenticated registration. Five focused backend tests and the
  Firestore/Storage access checks passed. No real Provider account was created.
- Employer Billing, real Services payments, staging and public store
  releases were not changed.
