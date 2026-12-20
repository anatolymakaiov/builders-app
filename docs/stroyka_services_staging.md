# STROYKA Services: isolated staging and GoCardless Sandbox

## Status as of 2026-12-11

The separate project `stroyka-staging` (STROYKA Staging, project number
`701057393811`) is active. Its default Hosting site is
[stroyka-staging.web.app](https://stroyka-staging.web.app); no STROYKA Hosting
release has been uploaded. The Web app is registered
(`1:701057393811:web:71e7eb0377125d630d5966`); Email/Password Auth is enabled
with only the two staging Hosting domains authorized. Firestore `(default)`
is Native Standard in London (`europe-west2`) with deletion protection and
the initial closed access policy. Blaze is off. Storage, Functions,
application rules and indexes, hosted catalogue, synthetic accounts, payment
secrets and the GoCardless webhook are not provisioned yet.

Aliases: `production` and the unchanged `default` point to
`builder-jobs-app`; `staging` points to `stroyka-staging`. Always use the
literal project ID or the checked wrapper below. The
[Auth-only config](../firebase.staging-auth.json) has been applied to staging
only and deliberately does not change `firebase.json`.

Functions already select Node.js 24 in `functions/package.json`. Google lists
[Node.js 24 for Cloud Run functions](https://docs.cloud.google.com/functions/docs/runtime-support);
the Firebase CLI recognizes `nodejs24`. The checked lockfile uses
`firebase-admin` 14.6.0 and `firebase-functions` 7.4.0 and passed local tests
under Node.js 24.24.0. Verify `buildConfig.runtime` on the deployed revision:
the exact managed patch is not inferred from the local binary.

## Billing, regional placement and access

1. In [staging billing](https://console.firebase.google.com/project/stroyka-staging/usage)
   authorize linking the approved account and enable Blaze only on
   `stroyka-staging`. Create a monthly
   [Cloud Billing budget](https://docs.cloud.google.com/billing/docs/how-to/budgets)
   limited to this project: GBP 10 with actual-cost alerts at 50%, 80% and
   100%. The billing account determines currency; agree an equivalent with
   the owner if needed. Alerts are not a hard spending limit.
2. Where available, consider a separate
   [service-scoped spend cap](https://docs.cloud.google.com/billing/docs/how-to/budgets-spend-caps)
   for staging Cloud Run functions, within the proposed GBP 10 budget. It
   pauses eligible workloads only, does not cap Firestore, Storage or other
   charges, and enforcement is not instantaneous. Skip recurring schedules,
   warm instances and private networking in initial QA. Target
   `minInstances: 0` and at most 3 instances per initial staging callable
   where practical. Check deployed limits before enabling features.
3. Production metadata was read only: Firestore is in London; Storage and
   Functions are in `us-central1`. Use `europe-west2` for the new staging
   Storage bucket as well as Firestore. Keep the initial Functions rollout in
   `us-central1` for compatibility with existing clients, which use the
   default callable routing. A European Functions rollout needs a coordinated
   staging-only region and client-routing change, including triggers and the
   webhook URL. Auth, Hosting and Secret Manager's default replication do not
   inherit the Firestore region.
4. After approval, provision the staging bucket and rules service agent,
   Functions runtime identities and Secret Manager. Scope permissions and
   Application Default Credentials (ADC) to the staging operator. No local
   Google Cloud CLI or ADC was detected during setup. Verify project ID and
   number across every resource. Never copy production users, documents,
   media, payment credentials, service-account keys or custom domains.

## Sandbox credentials

Create an isolated [GoCardless Sandbox account and access token](https://docs.gocardless.com/docs/getting-started/set-up).
Use a dedicated Services token with write permissions in Sandbox, never a
live or Employer token. Set the two secrets with the CLI prompt (not with
an inline value, shell history, screenshots, chat or logs):

```bash
STAGE='stroyka-staging'
fb_stage() {
  [[ "$STAGE" == 'stroyka-staging' ]] || return 1
  firebase "$@" --project "$STAGE"
}
fb_stage functions:secrets:set STROYKA_SERVICES_GC_SANDBOX_TOKEN
fb_stage functions:secrets:set STROYKA_SERVICES_GC_SANDBOX_WEBHOOK_SECRET
```

Set the second secret from the GoCardless Sandbox webhook configuration. The
named Firebase HTTPS endpoint is expected to be
`https://us-central1-stroyka-staging.cloudfunctions.net/serviceProviderSandboxWebhook`;
confirm the deployed URL before sending events. If the Dashboard requires an
existing endpoint before setup, bootstrap it with a temporary random secret
stored only in staging Secret Manager and with billing flags off. Then store
the real Sandbox webhook secret in the same staging secret, redeploy only the
webhook and confirm its new revision. Never allow unsigned requests.

Verify each secret's project and enabled version using Secret Manager metadata
(for example, `gcloud secrets versions list NAME --project "$STAGE" --filter='state=ENABLED' --format='value(name)'`).
Do not use `secrets:access`. Put only the non-secret origin
`STROYKA_SERVICES_SANDBOX_ORIGIN=https://<staging-project-id>.web.app` in the
ignored `functions/.env.<staging-project-id>`. The server requires the exact
matching default Firebase Hosting HTTPS origin (no trailing slash); it will
not permit the production aliases, other projects or custom origins.

## Deployment and build sequence

1. Verify the project and operator using `firebase projects:list` and the
   Firebase console. Set `feature_flags/stroyka_services` from
   [the default-off template](stroyka_services_staging_flags.json), with
   `stagingProjectId` replaced by the verified ID. Do not enable billing yet.
2. Deploy only the reviewed staging resources:
   `fb_stage deploy --only firestore:rules,firestore:indexes,storage`.
   Deploy [the named Services Functions](stroyka_services_release_checklist.md#exact-release-scope-for-future-authorized-rollout)
   in scoped groups with `fb_stage deploy --only functions:<export>,...`.
   Verify indexes are ready and check the webhook's runtime and URI:

```sh
gcloud functions describe serviceProviderSandboxWebhook --gen2 \
  --region=us-central1 --project="$STAGE" \
  --format='value(buildConfig.runtime,serviceConfig.uri)'
```

3. With approved Application Default Credentials scoped to the staging project,
   validate the 391-row built-in catalogue, apply twice and compare results.
   The staged writer requires the matching environment project ID, exact
   Firestore marker and explicit billing-off flag; it refuses custom manifests
   and preserves administrator changes. The second run must make no writes.

```sh
export STROYKA_STAGING_PROJECT_ID="$STAGE"
node functions/service_taxonomy_seed.js --staging --dry-run --project="$STAGE"
node functions/service_taxonomy_seed.js --staging --apply --project="$STAGE"
node functions/service_taxonomy_seed.js --staging --apply --project="$STAGE"
```

4. Obtain the staging Web app's config using `fb_stage apps:list WEB` and
   `fb_stage apps:sdkconfig WEB "$STAGE_WEB_APP_ID" --json`, or the corresponding
   staging Firebase console. Fill a copy of [the Web-only defines template](stroyka_services_staging_web_defines.json)
   in `build/stroyka-staging-web.json` using the staging config only. Web Firebase
   API keys are client configuration; GoCardless credentials are server-only.
   Check that ID, sender, app, auth domain and bucket all match the same staging
   project. Keep the build separate from the default output. For the
   authorized staging deploy, derive a local, ignored Hosting config with
   the existing headers and rewrites and the staging-specific output folder:

```sh
flutter build web --release -t lib/main_web.dart \
  --dart-define-from-file=build/stroyka-staging-web.json \
  --output=build/stroyka-staging-web
node -e 'const fs = require("node:fs"); const {hosting} = require("./firebase.json");
  fs.writeFileSync("build/staging-hosting.json", JSON.stringify({
    hosting: {...hosting, site: "stroyka-staging", public: "stroyka-staging-web"},
  }));'
fb_stage deploy --only hosting --config build/staging-hosting.json
```

5. Verify the deployed Web app uses only staging Firebase for Auth, Functions,
   Firestore and Storage before signing in. Enable catalogue, onboarding,
   proposals and discovery in stages on staging only. Verify effective plan
   prices in `service_plan_catalogue/current` or its defaults: Basic GBP 19,
   Professional GBP 39 and Featured GBP 79 per month. Enable
   `sandboxBillingEnabled` only after signing, origin and test users are ready.
   Use privately issued staging Admin access and separate synthetic Provider,
   Worker and Employer accounts. Keep native checkout unavailable.

## Synthetic accounts and physical-device QA

- Use separate controlled test addresses for Worker, Employer, Provider and
  Admin. Create Worker and Employer through normal registration and verify
  them through the intended workflow. Use approved staging test phone numbers
  where needed, never real customer details. Enable Provider onboarding only
  after catalogue initialization. Only the staging operator should bootstrap
  the first Admin by assigning an active Admin role server-side in the staging
  `users` record; ordinary registration must never assign it. Keep credentials
  in the owner's password manager, not in Git or logs.
- Current `lib/main.dart` uses production Firebase options at app startup
  and in the background messaging handler. A Dart flag alone will not isolate
  iOS or Android native Firebase initialization. Do not use current mobile
  builds against staging.
- Proposed QA setup: add an Android staging flavor and iOS staging scheme
  with distinct IDs (for example `com.makaiov.builderjob.staging`), labels,
  Firebase app registrations and native config files. Use development signing;
  leave release IDs, platform configs and signing unchanged. Supply staging
  Dart options in both initialization paths and fail closed if they disagree
  with native resources or target the wrong project. Confirm linked-account
  initialization inherits staging options. Audit hard-coded production email
  links, native URL schemes, callable region and FCM; leave social login and
  push disabled until there are dedicated staging integrations.
- Before sideloading, inspect the APK/app for staging IDs and production
  connection paths; verify live staging Auth, Firestore, Storage and
  Functions traffic on device only with synthetic identities. Keep live
  payments, native checkout and production notifications unavailable. No
  native tooling, code or signing was changed during this setup.

## Acceptance evidence

| Area | Local evidence | External staging requirement |
| --- | --- | --- |
| Firebase and catalogue | Firestore/Storage emulator; 391 created, 391 unchanged on second import (3 categories, 25 subcategories, 363 entries) | Verify isolated services, ready indexes and repeat the two imports on staging |
| Web | The release build using the actual staging Web config passed. Its JS contains the staging App ID/Auth/Storage markers and no production project ID/number or service secret names. The empty Hosting site returns HTTP 404 until the first release. | Confirm actual startup network targets and auth after an approved staging deploy |
| Basic / Professional / Featured | Local plan access and mocked billing tests | Authorize each price independently in the hosted Sandbox flow with [official test details](https://docs.gocardless.com/docs/developer-resources/testing-and-sandbox); inspect billing requests, mandates, subscriptions and confirmed payment |
| Payment and webhook | Mock provider API and locally signed webhook payloads exercise confirmation, failure, late failure, chargeback handling, cancellation, expiry, duplicate and out-of-order events, replacement and reactivation | Use authentic Sandbox-signed events; verify signature rejection, event ownership/correlation, no entitlement for hosted return alone, scheduled change/cutoff, and replay where supported. Record unsupported transitions separately; use no real banking data |
| Entitlements/Admin | Local emulator exercises organic discovery, gallery/statistics gates, Featured priority, review, moderation, audited operations and listing expiry | Repeat grant/management and end-to-end provider/Worker/Admin journeys, including profile retention after expiry |
| Existing surfaces | Local Flutter/Chrome and platform compile checks | Run authenticated Worker, Employer, Provider/Admin smoke tests (Jobs, Applications, Chats, Calendar, Sites, Workforce, Smart Offer, four locales). Separately provision approved stage-only AI credentials for Worker Ask STROYKA / AI Vacancy Creation and keep Employer Billing isolated from live credentials |

For real scenarios, record anonymized correlation identifiers, plan/amount,
signed event delivery, subscription transition and effective dates, before/after
rights, and whether the case was delivered externally, simulated locally, or
not supported by the Sandbox. Verify plan changes do not automatically prorate,
existing paid benefits survive only to the documented cutoff, new benefits
require confirmed replacement payment, and cancellation and expiry preserve
profile data. A mock, an admin grant or a browser return is not payment proof.
Follow the [GoCardless webhook guide](https://docs.gocardless.com/docs/getting-started/stay-up-to-date-with-webhooks).

## Remaining gates

The staging project, Web app, Auth and initial Firestore are ready. Owner
Blaze/budget approval, staging ADC and remaining resource deployments,
dedicated Sandbox credentials and hosted end-to-end evidence are still
required. Run hosted security, rule/index, device and operational monitoring
checks before considering production. Production rollout, mobile distribution
and real commercial payments are separate approvals.

## Deployment update: 2026-12-19

- Blaze was confirmed enabled. The owner confirmed GBP 10 budget and spend
  cap; the budget metadata API returned HTTP 500, so those limits were not
  independently verified or changed.
- Firestore rules and indexes, London Firebase Storage and its rules, and
  the staging Hosting release were deployed. Catalogue import inserted 391
  records and the repeat import reported 391 unchanged. The Web release
  responds with HTTP 200; its compiled JS contains staging project markers
  and no production project ID or Services secret names.
- Both dedicated Secret Manager version 1 entries are enabled and the staging
  runtime identity has secret access. All 30 deployed Services functions,
  including the three projection triggers, are ACTIVE with zero warm instances
  and at most three instances. All 56 composite indexes are READY, including
  eight Services indexes. Container image
  cleanup is configured for one day.
- The named Sandbox webhook is deployed at the registered HTTPS URL. An
  unsigned request was rejected with HTTP 401. Authentic webhook delivery
  remains unverified.
- Three synthetic Providers, a Worker, an Employer and an Admin were created
  using staging identities only. Test login details are kept in the ignored,
  owner-readable `build/staging-synthetic-accounts.local.json`, not Git or logs.
  Provider onboarding succeeded via the deployed callables. No entitlement
  was granted. Real checkout initiation for all three plans failed because
  GoCardless returned HTTP 401; verify the Sandbox token before retrying.
  Worker and Employer directory queries returned zero results and their
  requests for Provider billing were denied (HTTP 403). The checkout flag
  was returned to false pending external authorization and signed webhook
  verification; catalogue, onboarding and discovery remain enabled.
- Staging Web sign-in reached the Provider role but its registration-availability
  callable returned HTTP 403 after a failed initial function creation. The
  standard callable invocation IAM setting needs owner approval before repair.

For manual acceptance, use https://stroyka-staging.web.app with a staging-only
account; open Billing, select a plan, accept the test recurring terms, and
open the hosted Sandbox setup. Use only the [official Bacs test bank details](https://docs.gocardless.com/docs/developer-resources/test-bank-details)
and synthetic customer information. After return, refresh Billing. No trial
entitlement appears until the mandate and subscription have been verified by
the backend. Complete the remaining lifecycle acceptance gates above using
the actual Sandbox, not administrative grants.

## Authentication diagnosis: 2026-12-20

- The owner approved the narrowly scoped standard Cloud Run invocation IAM
  correction for `serviceProviderRegistrationAvailable`. Its response contains
  only a registration availability boolean. HTTP 200 and authenticated Provider
  Web entry were verified after the correction.
- Redeployed only the five existing Services Sandbox billing/webhook functions.
  They use Node.js 24, runtime identity `701057393811-compute@developer.gserviceaccount.com`,
  version 1 of the dedicated staging token (enabled), and zero to three instances.
  Each new revision receives 100% of its traffic. The diagnostic refresh revision
  was `refreshserviceprovidersandboxbilling-00002-ges`.
- An authenticated staging administrator can call
  `refreshServiceProviderSandboxBilling` with `{diagnoseSandbox: true}` from the
  configured staging origin even while checkout is disabled. It performs only
  `GET https://api-sandbox.gocardless.com/creditors?limit=1` and returns safe
  status/category metadata and boolean credential-format checks, never creditor
  information or credential material. Non-admin access was rejected with 403.
- Actual read-only result: HTTP 401, error code 401, type `invalid_api_usage`,
  reason `access_token_not_found`. The bound value is present and has no
  whitespace, Bearer prefix or wrapping quotes. The outgoing header is
  constructed as `Authorization: Bearer <bound secret>` with API version
  `2015-07-06`. This establishes that GoCardless does not recognize the token
  in Sandbox independently of subscription payload or creation. The exact
  reason for the token's invalidity (wrong environment, revoked/deleted or
  otherwise unrecognized) cannot be determined from this response alone.
  No rotation or secret mutation was performed. See the official
  [GoCardless API FAQs](https://support.gocardless.com/hc/en-ca/articles/17144694410652-API-FAQs).
- The [GoCardless Sandbox documentation](https://docs.gocardless.com/docs/developer-resources/testing-and-sandbox)
  explicitly documents the Sandbox `Origin` header. The origin check remains,
  alongside mandatory signature verification and resource ownership checks.
  Deployed ingress rejected unsigned and invalid signature requests with 401.
  An authentic dashboard-sent test webhook is still required to verify the
  actual header and signature; diagnostics now record only origin category and
  HTTP status. Checkout stays off until the external authentication gate passes.

## Real Sandbox acceptance: 2026-12-20, version 2

- Both corrected secret versions were verified ENABLED. Redeployed all five
  affected functions; all active bindings use version 2 and 100% traffic goes
  to their latest revisions. The real admin `GET /creditors` probe returns 200.
- All three plans completed actual hosted Sandbox Direct Debit setup using
  synthetic payers and GoCardless test bank details. Verified mandates and
  subscriptions activated calendar-month trial rights, from 2026-12-20 to
  2027-01-20, with first collection scheduled for 2027-01-21. No manually
  granted entitlement was used. Authentic webhook receipts and HTTP 204 with
  Sandbox Origin confirm both signing and event correlation.
- Submitted and approved all three synthetic listings. Worker and Employer
  queries each returned three matching providers; only Featured was sponsored.
  Basic had neither gallery nor statistics rights; both higher plans had both.
- Cancelled all three trials through the deployed callables. Directory results
  fell to zero. Repeated actual hosted checkout on each account, with no second
  trial. Official Sandbox name-triggered scenarios produced `paid_out` for
  Basic GBP 19 and Featured GBP 79, and `failed` for Professional GBP 39.
  All payment charge dates were 2026-12-24, with next renewal 2027-01-25.
  This exercises actual first recurring payments on reactivation, not the
  original trial's future January collection or a second monthly collection.
- Fixed early confirmed payments incorrectly appearing expired; confirmed
  future coverage is retained, starts on its charge date, and does not replace
  coverage currently in force. Four focused tests passed including emulator.
  Redeployed only the four reconciliation functions and rechecked live status.
  Cancelled the three reactivated subscriptions, preserving Basic and Featured
  paid access for 2026-12-24 through 2027-01-24, and no Professional rights.
  All synthetic profiles remain stored. Final receipt count: 88. Future
  effective-date activation/expiry and a second actual monthly collection
  have not been observed in elapsed time.
- Checkout remains enabled in staging only. The fresh `manual` Provider in
  the ignored `build/staging-synthetic-accounts.local.json` has completed
  onboarding, no entitlement, and an available first trial. Sign in at
  https://stroyka-staging.web.app and open Billing to choose any of the three
  plans and initiate a fresh hosted checkout. Do not reuse expired checkout
  links. No production infrastructure, Employer Billing, budget or mobile
  artifacts were changed.
