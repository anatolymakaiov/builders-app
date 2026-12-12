# STROYKA integrated tester release

Baseline: `2778a7cf381873bd5d1f613f38eebc20756db40f`. Repository:
`anatolymakaiov/builders-app`, `main`. Production: `builder-jobs-app`.
Staging: `stroyka-staging`; no staging changes. This record covers the
release candidate, not a completed deployment.

## Release gate

A metadata-only read of the active production Firestore rules confirmed that
chat documents permit authenticated reads without a participant check.
No production chat or customer records were read. The candidate restricts
chat documents, previews and message reads to participants or operational
admins and protects chat media in SDK access and the Web image converter.
The local regression covers direct/team/legacy reads, participant list queries,
ordinary-account denials and attachment/voice permissions.

Older installed Mobile builds subscribe to all chats and query unread chats
without proving participant access. Turning on strict rules against those
clients would break list loading and badge counts. Firebase evaluates the
potential result set of each query; it does not filter results for the client.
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

## Coordinated Firebase manifest

All production commands must specify `--project builder-jobs-app`. No
component in this manifest was deployed. Do not run a generic Firebase deploy.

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

Production catalogue count at audit: **0**. The checked-in catalogue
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
  [Firebase URL](https://builder-jobs-app.web.app) returned HTTP 200 for the
  existing deployment. This does not prove the candidate or private features
  are live. Verify actual authenticated Worker/Employer/Provider/Admin startup
  on desktop and portrait after release.
- **Android:** Google Play showed `1.0.0 (20)` active on Internal Testing.
  Candidate: `1.0.0 (21)`, `com.makaiov.builderjob`, production connected.
  After approval/upload to **Internal Testing only**, use the opt-in link on
  Play Console → Internal testing → Testers, sign in with the invited Google
  account, then update without uninstalling. No new opt-in was issued.
- **iOS:** TestFlight showed `1.0.0 (19)`; App Store Connect required a new
  login before the complete upload history could be checked. Confirm build 21
  is unused in **TestFlight → iOS → Build Uploads**. Existing signing must
  resolve an Apple Distribution identity or the configured Xcode-managed
  equivalent for team `89997TGG98`; no local Distribution identity was visible.
  After signed upload and processing, use the existing **STROYKA Internal**
  group, complete export compliance according to the actual implementation,
  then update STROYKA in TestFlight. No public submission.
- The candidate retains the existing Worker, Employer, Provider and Admin code
  and en/ru/uk/pl locales. Feature flags, production accounts and real-device
  evidence govern actual availability. No new full QA cycle was started.

## Verified artifacts

Code SHA used for all three local builds: `86174081764e1fbc3d9839b2b87760daef39c35b`.
No deployment SHA exists for this candidate. Local native configuration was
preserved and deliberately excluded from the commit; the inspected artifacts
use the production Firebase project, not staging or emulator configuration.

| Target | Verified local result |
| --- | --- |
| Web | `build/web`, JavaScript release. Production project marker confirmed. |
| Android | `build/app/outputs/bundle/release/app-release.aab`, signed. Bundletool and JAR verification passed. Manifest: `com.makaiov.builderjob`, `1.0.0 (21)`; the arm64 Flutter binary reports Dart 3.13.7. SHA-256: `e46efb08f89a1d2a86b2cce6d23d243c1b701b52309176f7e4fd0fef3552b9e0`. |
| iOS | `build/ios/iphoneos/Runner.app`, unsigned device Release only. App plist: `com.makaiov.builderjob`, `1.0.0 (21)`; embedded Apple Firestore 12.19.3. Not a signed archive or IPA. |

`flutter gen-l10n`, `flutter analyze` and `git diff --check` passed.
Flutter: 475 passed, 11 emulator-only cases skipped in the VM run. Backend
and Emulator Suite (Firestore/Storage): 123 passed.

Never claim the Web and store releases are available merely because local
builds completed. No hosted rules, Functions, indexes, Hosting, payments,
staging Blaze or store release changed during this preparation.
