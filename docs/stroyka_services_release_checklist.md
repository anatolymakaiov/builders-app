# STROYKA Services release checklist

Phase 07 starts from `12ecbb01735c06ff64c923df5d698c07e05d2b31`. This is a
source integration and local QA milestone, not a production authorization.
Keep Services rollout flags false (or missing) outside authorized testing.

## Release blockers

- The isolated `stroyka-staging` Spark project, staging Email/Password Auth
  and closed London Firestore exist. Do not publish the app or deploy the
  remaining stack until the owner has confirmed staging Blaze and the
  project-scoped GBP 10 budget. Follow the
  [staging setup and verification runbook](stroyka_services_staging.md).
- [Security remediation](stroyka_security_remediation.md) records the patched
  SDKs and zero final npm findings. Use Flutter 3.47.8 / Dart 3.13.7 or later
  and keep the verified Firestore Apple 12.19.3 backport or a supported newer
  patch. Recheck the audited lock and managed Node runtime before staging.
  A local build or Git push does not update deployed Functions or already
  installed mobile apps; follow the release gates below.
- No real-device acceptance or isolated, hosted GoCardless Sandbox mandate
  and signed webhook was confirmed. The checked-in tests mock the payment
  provider or use an administrator test grant. Do not enable real charges.
  See the [isolated staging runbook](stroyka_services_staging.md) for required
  access, verification, and remaining GoCardless Sandbox gates.
- Retest authenticated Worker, Employer, Provider and Admin in staging, including
  notification delivery, regulator workflow, photos and app relaunch. Capture
  directory latency/read counts for representative live-scale fixtures. Local
  correctness tests are not production performance measurements.

## Exact release scope (for future authorized rollout)

1. Back up relevant Firestore collections and baseline reversion flags. Confirm
   staging Firebase identities and the Storage rules service agent. Stage
   `firestore.rules`, `firestore.indexes.json`, `storage.rules`. Existing Services
   indexes: taxonomy lookup/rank, geo keys/expiry, published entries
   publicationState/publishedAt, review provider/visible/name, notification
   targetType/createdAt and existing TTL settings. Phase 07 adds the three
   entitlement aggregates on status/listing, optional plan/source and
   listingStartsAt/listingExpiresAt, taxonomy active/type, and moderation
   state/subject/kind. Wait for indexes to become ready. Emulator tests do not
   certify production index readiness.
2. Deploy these named Functions only if they are new or differ from the
   target version. Core Services manifest (fresh staging project):

   | Group | Exports |
   | --- | --- |
   | Workspace, media | `serviceProviderRegistrationAvailable`, `beginServiceProviderRegistration`, `getServiceProviderWorkspace`, `saveServiceProviderWorkspace`, `listServiceProviderMedia`, `readServiceProviderMedia`, `addServiceProviderMedia`, `removeServiceProviderMedia` |
   | Catalogue | `browseServiceTaxonomy`, `getServiceTaxonomyEntry`, `proposeServiceTaxonomyEntry`, `reviewServiceTaxonomyProposal`, `putServiceTaxonomyEntry`, `manageOwnServiceProposals` |
   | Admin | `readServiceManagement`, `updateServiceManagement`, `manageServiceProviderPhotos` |
   | Discovery | `serviceDirectoryAvailable`, `findServiceDirectoryLocalities`, `searchServiceDirectory`, `getServiceDirectoryProfile`, `getServiceDirectoryImage`, `reportServiceDirectoryProvider`, `syncPublicServiceProviderProfile`, `syncServiceProviderIdentity`, `syncServiceDirectoryEntitlement` |
   | Reviews/statistics | `listPublicServiceReviews`, `submitServiceReview`, `getOwnServiceReview`, `getServiceReviewNotice`, `listProviderServiceReviews`, `respondToServiceReview`, `reportServiceReview`, `listServiceReviewModeration`, `moderateServiceReview`, `getServiceProviderStatistics`, `recordServiceProviderContact` |
   | Billing | `getServiceProviderBilling`, `setServiceProviderBillingAdmin`; in isolated Sandbox only: `startServiceProviderSandboxBilling`, `refreshServiceProviderSandboxBilling`, `changeServiceProviderSandboxPlan`, `cancelServiceProviderSandboxBilling`, `serviceProviderSandboxWebhook` |

   Reuse the existing `sendUserNotificationPush` deployment; review its
   operational availability. Use `--only functions:<export>,...` in scoped
   groups. Phase 07 changes the workspace get/begin/save handlers, media
   add/remove, catalogue browse/get/put/review and own proposals, admin handlers,
   discovery search/profile/image/review-list/report and sync triggers,
   review submit/queue/moderate, provider statistics/contact, and billing plan
   readers/mutators. Do not redeploy unrelated Functions.
3. Seed manifest: `functions/data/service_taxonomy_uk.json`; validate with
   `node functions/service_taxonomy_seed.js --dry-run`. Within the local
   Firestore emulator, run `--apply --project=demo-stroyka-services` twice.
   Hosted imports are allowed only for verified isolated staging via
   `--staging`, the named project marker and approved operator credentials.
   The script refuses production imports and preserves admin edits and IDs.
   Phase 07 stores `searchName` on new saves; older profiles are recoverable
   by UID or status. Use a bounded admin backfill for existing names if needed.
4. `service_plan_catalogue/current` is optional: default GBP pence values are
   1900/3900/7900. Record plan revisions with the admin callable. In an
   isolated project only, configure the secrets, origin, and verified webhook
   listed in [billing](stroyka_services_billing.md). Production `builder-jobs-app`
   intentionally refuses Sandbox checkout. No live commercial path exists.
5. Build Web with `flutter build web --release -t lib/main_web.dart`; Hosting
   publishes `build/web` only. Use the documented staging defines and staging
   project for acceptance. Validate 390/430, 768 and 1440 px. Verify SDK
   upgrades and physically test Android and iOS before any store submission.
6. Staging order: catalogue, onboarding, proposals, directory; then grant-based
   discovery and moderation, then Sandbox separately. Production defaults stay
   off. The four steps individually correspond to `catalogueEnabled`,
   `providerOnboardingEnabled`, `catalogueProposalsEnabled`, and
   `publicDirectoryEnabled` under `feature_flags/stroyka_services`.
   `sandboxBillingEnabled` stays off on production.

## Rollback and monitoring

1. Disable directory visibility and payment start first. Do not delete
   accounts, reviews, grants, taxonomy IDs, or agreement history. Consult the
   payment runbook before changing webhook processing for an in-flight mandate.
2. Roll back Hosting to the last known release. Roll back only affected
   Functions, with features still disabled. Do not rely on a pre-Phase-07
   function to enforce new holds or regulated-service permissions. Keep
   deny-by-default Storage and Firestore boundaries in place.
3. Check callable failures, audit completeness, amount/plan snapshots, queue
   age, stale search index and median/p95 latency. Admin pages fetch at most 20
   records, review queues 15, and gallery draft metadata 82. Directory uses
   bounded geo partitions and batched reads (360 candidates, 16 results/page),
   reads current policy/entitlements to avoid stale exposure, and pages search
   aliases and replacement lookups. Stats read one aggregate or up to 30 daily
   buckets, not per-visitor events. Measure the cost of repeated directory
   pagination and cap/observe image demand before raising exposure.

## Local verification record

- Full Flutter regression suite; Chrome admin smoke and layout tests at
  390, 430, 768 and 1440 logical pixels in EN, RU, UK and PL. Provider
  workspace tests also cover the profile flag selector and saved draft resume.
- The Firestore/Storage integration test runs real local transactions from
  separate provider registration through cumulative multi-category selection,
  proposal clarification and approval, publication, privileged media access,
  Worker/Employer directory results, statistics, a pending and approved
  review, complaint resolution, a plan rights change and eventual expiry.
  It checks audit and history preservation and denies direct/unauthorized
  writes. The local seed import validated 391 records (363 leaves, including
  69 source-verified qualifications); a second pass returned 391 unchanged.
- Android debug and release compile, iOS arm64 simulator compile and unsigned
  release archive, and Web JS release are compile checks, not device acceptance.
  No staging credentials or device acceptance runs were used. Keep the live
  payment and release gates above open until confirmed.
