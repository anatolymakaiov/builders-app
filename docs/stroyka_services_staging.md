# STROYKA Services: isolated staging and GoCardless Sandbox

## Status as of 2026-12-11

The authenticated Firebase CLI listed only the production project. No isolated
Firebase project, Web URL, enabled secret version or GoCardless webhook was
verified. `stroyka-staging` and `https://stroyka-staging.web.app` are proposals,
not provisioned resources. The proposal requires an available, globally unique
project ID with a separate `staging` segment. No cloud deployment, cloud seed,
GoCardless request, live payment or live mandate change was performed.

Functions already select Node.js 24 in `functions/package.json`. Google lists
[Node.js 24 for Cloud Run functions](https://docs.cloud.google.com/functions/docs/runtime-support);
the Firebase CLI recognizes `nodejs24`. The checked lockfile uses
`firebase-admin` 14.6.0 and `firebase-functions` 7.4.0 and passed local tests
under Node.js 24.24.0. Verify `buildConfig.runtime` on the deployed revision:
the exact managed patch is not inferred from the local binary.

## Owner setup and isolation

1. Share the exact existing staging project ID and confirm that the deployment
   operator can access it, or authorize creation of a new project and agree on
   its billing account and budget first. [Firebase Blaze](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans)
   is required for the planned cloud stack. Budget alerts do not cap charges.
2. In the isolated project, provision Firebase Authentication (email/password
   for synthetic test identities and staging authorized domains), default
   Firestore in Native mode, Storage with its own project bucket, Functions
   with appropriate runtime/deployment identities, default Hosting and
   Secret Manager. Scope all access to staging, including the Storage rules
   service agent and seed operator. Do not copy production users, documents,
   media, payment credentials or custom domains. Verify project ID and number
   across every resource and service identity.
3. Create an isolated [GoCardless Sandbox account and access token](https://docs.gocardless.com/docs/getting-started/set-up).
   Use a dedicated Services token with write permissions in Sandbox, never a
   live or Employer token. Set the two secrets with the CLI prompt (not with
   an inline value, shell history, screenshots, chat or logs):

```bash
STAGE='<verified-isolated-project-id>'
fb_stage() {
  [[ "$STAGE" =~ ^[a-z][a-z0-9-]{4,28}[a-z0-9]$ &&
    "-$STAGE-" == *-staging-* && "$STAGE" != demo-* &&
    "$STAGE" != builder-jobs-app ]] || return 1
  firebase "$@" --project "$STAGE"
}
fb_stage functions:secrets:set STROYKA_SERVICES_GC_SANDBOX_TOKEN
fb_stage functions:secrets:set STROYKA_SERVICES_GC_SANDBOX_WEBHOOK_SECRET
```

Set the second secret from the GoCardless Sandbox webhook configuration. The
named Firebase HTTPS endpoint is expected to be
`https://us-central1-<staging-project-id>.cloudfunctions.net/serviceProviderSandboxWebhook`;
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
   project. Build using these defines and check the output before uploading:

```sh
flutter build web --release -t lib/main_web.dart \
  --dart-define-from-file=build/stroyka-staging-web.json
fb_stage deploy --only hosting
```

5. Verify the deployed Web app uses only staging Firebase for Auth, Functions,
   Firestore and Storage before signing in. Enable catalogue, onboarding,
   proposals and discovery in stages on staging only. Verify effective plan
   prices in `service_plan_catalogue/current` or its defaults: Basic GBP 19,
   Professional GBP 39 and Featured GBP 79 per month. Enable
   `sandboxBillingEnabled` only after signing, origin and test users are ready.
   Use privately issued staging Admin access and separate synthetic Provider,
   Worker and Employer accounts. Keep native checkout unavailable.

## Acceptance evidence

| Area | Local evidence | External staging requirement |
| --- | --- | --- |
| Firebase and catalogue | Firestore/Storage emulator; 391 created, 391 unchanged on second import (3 categories, 25 subcategories, 363 entries) | Verify isolated services, ready indexes and repeat the two imports on staging |
| Web | Default/release and isolated fixture compiled; fixture project and synthetic client config only | Confirm actual startup network targets and auth against staging; no production deployment |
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

An accessible isolated Firebase project, owner's billing approval if needed,
dedicated Sandbox credentials and end-to-end external evidence are all still
required. Run hosted security, rule/index, device and operational monitoring
checks before considering production. A production rollout, mobile
distribution or real commercial payment approval is separate and not part
of this work.
