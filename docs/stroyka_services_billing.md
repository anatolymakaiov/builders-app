# STROYKA Services billing: Sandbox only

## Architecture and catalogue

Phase 06 reuses the existing GoCardless Sandbox HTTP helpers, raw-body
HMAC verification, and confirmed-payment classifications. The Employer
configuration, plans, subscriptions, mandates, webhook, and grace handling
are unchanged. Services uses distinct Firebase collections, payment-resource
correlations, secret bindings and webhook. A Services plan cannot satisfy an
Employer entitlement, and an Employer subscription cannot grant Services access.

| ID | Default monthly price | Included |
| --- | --- | --- |
| `service_basic` | GBP 19 | Listing, standard profile, logo, contacts, reviews and organic results |
| `service_professional` | GBP 39 | Basic plus expanded profile media and statistics |
| `service_featured` | GBP 79 | Professional plus relevant Sponsored ordering |

Providers may select legitimate services across all categories on any plan.
An authorized admin can version prices for new purchases. Each accepted
checkout snapshots an immutable plan, price, currency and feature set.
Provider-facing payment history exposes only dates, amounts and status.

## Lifecycle and reconciliation

- Web on the configured staging origin asks for explicit agreement to the
  monthly test subscription, then creates a Billing Request and hosted flow.
  GoCardless collects the test customer and bank details. Returning from the
  hosted page is not proof of payment. A fulfilled request and active Bacs
  mandate allow a recurring subscription to be created. For a first Sandbox
  purchase, the verified mandate and confirmed subscription create a one-calendar-
  month trial using the accepted plan. The first collection is scheduled no
  earlier than the trial end and the mandate's next possible charge date. The
  trial schedule is persisted before the external creation call for safe retries.
  The standalone complimentary trial is not available on this configured staging
  path. Stopping the Sandbox renewal also ends its trial access.
- The first independently fetched `confirmed` or `paid_out` payment for the
  matching Services subscription, amount, currency and mandate opens its paid
  interval. Events do not set status directly. Signed webhooks identify the
  private resource mapping and refetch canonical state; idempotent writes,
  event receipts and short leases protect against replays and concurrent
  checkout, switch or cancellation. The webhook returns a retriable failure
  if reconciliation is not confirmed.
- No automatic additional retry collections are created for failed payments.
  A latest due failure or chargeback removes the affected paid rights; existing
  unrelated paid periods are handled independently. The backend refuses to
  extend rights past the paid interval; expiry is checked at use time.
- Changes use the documented cancel-and-recreate pattern, with the proposed
  price and next effective date shown before confirmation. No proration.
  The app refuses changes within seven days of the intended collection, before
  the mandate's next possible collection date, or when the old subscription
  already has a payment for that period. New benefits require the first
  confirmed replacement payment. Old paid benefits remain until their cutoff.
  If the replacement call fails, the saved change is resumed using the same
  external idempotency key; Web Refresh can retry, or the owner can cancel.
- Cancellation stops the recurrence, not the bank mandate. An already
  submitted payment can still settle. Unexpired confirmed access remains;
  after expiry a fresh test checkout can reactivate. No transition removes
  the profile, canonical selections, private media or reviews.
- Admins can issue complimentary, promotional and test grants with explicit
  start, expiry and reason, and revoke or suspend them. Actor and operation
  are audited. Overlapping paid and administrative grants are refused.

## Mobile policy boundary

iOS and Android can register, manage the profile, view billing status and
history, and cancel an existing eligible test renewal without an external
purchase link. They have no checkout, upgrade/downgrade action, purchase
webview, deep link, or instruction to buy on Web. This phase does not claim
Mobile purchase compliance or enable commercial rollout.

[Apple Review Guidelines §3.1.1 and §3.1.3](https://developer.apple.com/app-store/review/guidelines/#payments)
cover digital purchases. The advertising-management exception does not fit:
STROYKA displays Services listings and Sponsored placement in the same app.
[Google Play Payments §§2, 4, 8, 9](https://support.google.com/googleplay/android-developer/answer/9858738)
generally requires Play Billing for digital in-app features and restricts
steering outside enrolled country/program exceptions. No such exception or
enrolment is assumed. Review the eventual store-billing and cross-platform
entitlement design before offering paid Mobile plans.

## Verification and rollout blockers

### Task 03: publication and authorized testing

Private profile completion, plan preference and photo preparation do not create
a billing record or activate access. The owner workspace derives its publication
label from the existing moderation state, public-field validation, live listing
entitlement and directory eligibility. Submission and approval require a current
entitlement; a moderator can request changes using the same optimistic revision.
The existing verified-email requirement for publication submission remains; it is
not an account-creation or private-draft requirement. Regulated-service checks
remain in the directory. Expiry hides the directory listing, not its history.

No commercial charging terms are changed: Sandbox coverage starts according to
the authoritative confirmed charge period, not the moderation approval date.
Time spent waiting for moderation therefore consumes part of that period. Any
future change to charging or crediting moderation delays needs separate approval.

For manual production acceptance, an authorized administrator uses Services >
Subscriptions > Grant access, selects Test access and one Services plan, and
sets a finite date range and an audit reason. Replacing a testing grant switches
benefits without making a payment. Never use an Employer entitlement. Ordinary
accounts only choose a preference; no automatic paid benefits are assigned.

On 2026-12-18 the public Sandbox health endpoint responded HTTP 200. Staging
Cloud Billing was disabled; both dedicated secret version metadata requests
returned HTTP 403. No authorized GoCardless API call, hosted checkout, genuine
webhook or Sandbox-confirmed entitlement was verified. Minimum hosted prerequisite:
owner-approved Blaze for `stroyka-staging`, dedicated Sandbox credentials and
Secret Manager access, then staging-only deployment and signed webhook setup
as described in the runbook. Use official scenario simulators for paid out,
failed and cancelled mandate cases; resend the same signed event for replay.
Webhook ingress also requires the documented Sandbox Origin header. No live
credentials, mandates, charges or production checkout are used.

On 2026-12-19 the staging project was provisioned and its Web application
published. The three synthetic Provider accounts completed onboarding and
returned the expected GBP 19/39/79 plans without any entitlement. Their real
checkout requests reached GoCardless Sandbox but the API returned HTTP 401
for each. No hosted authorization, mandate or payment was verified. The
owner must check the dedicated Sandbox token and update its staging secret if
necessary. Redeploy only its bound billing functions after updating the secret.
The deployed webhook rejects unsigned requests with HTTP 401; this is not
evidence of successful authentic delivery. Do not mark the external lifecycle
as passed until the real hosted checkout and signed provider events succeed.

Local emulator tests use deterministic mock API responses, not real
bank details or a real GoCardless account. The external Sandbox needs a
separate staging Firebase project and Web origin, a dedicated Sandbox
access token and webhook secret, staging flags and the signed webhook
endpoint. Secret names: `STROYKA_SERVICES_GC_SANDBOX_TOKEN` and
`STROYKA_SERVICES_GC_SANDBOX_WEBHOOK_SECRET`. The HTTPS staging origin is
`STROYKA_SERVICES_SANDBOX_ORIGIN`. The code rejects the production project
and production origins for GoCardless checkout. Never reuse production or
Employer credentials. See the [staging runbook](stroyka_services_staging.md)
for the current deployment status, exact setup and external verification gates.

The Web entry point defaults to the unchanged production Firebase options.
An authorized staging build can supply the isolated Firebase **Web client**
options using [the staging defines template](stroyka_services_staging_web_defines.json);
do not put payment credentials in these defines. The project ID must identify
isolated staging, with matching sender/app IDs and project-specific Auth and
Storage hosts. Checkout uses the matching default HTTPS Hosting origin:

```sh
flutter build web --release -t lib/main_web.dart \
  --dart-define-from-file=build/stroyka-staging-web.json
```

Before rollout, run GoCardless hosted authorisation with official test bank
details and exercise confirmed, failed, late failure, chargeback, cancellation,
replayed webhook and replacement against the real Sandbox. Confirm schedule
and payout reconciliation, review failure handling and operational monitoring,
and obtain a separate approval for any commercial launch.

References: [GoCardless Sandbox](https://docs.gocardless.com/docs/developer-resources/testing-and-sandbox),
[subscriptions](https://docs.gocardless.com/docs/collect-payments/recurring-payments/subscriptions),
[mandates](https://docs.gocardless.com/docs/collect-payments/setting-up-mandates),
and [webhooks](https://docs.gocardless.com/docs/getting-started/stay-up-to-date-with-webhooks).
