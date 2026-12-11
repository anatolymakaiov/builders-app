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
  mandate allow a recurring subscription to be created; neither grants listing.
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

Local emulator tests use deterministic mock API responses, not real
bank details or a real GoCardless account. The external Sandbox needs a
separate staging Firebase project and Web origin, a dedicated Sandbox
access token and webhook secret, staging flags and the signed webhook
endpoint. Secret names: `STROYKA_SERVICES_GC_SANDBOX_TOKEN` and
`STROYKA_SERVICES_GC_SANDBOX_WEBHOOK_SECRET`. The HTTPS staging origin is
`STROYKA_SERVICES_SANDBOX_ORIGIN`. The code rejects the production project
and production origins for GoCardless checkout. Never reuse production or
Employer credentials. No deployment or external configuration is performed
by this phase.

The Web entry point defaults to the unchanged production Firebase options.
An authorized staging build can supply the isolated Firebase **Web client**
options using Flutter build defines; do not put payment credentials in these
defines:

```sh
flutter build web -t lib/main_web.dart \
  --dart-define=STROYKA_SERVICES_STAGING=true \
  --dart-define=STROYKA_STAGING_FIREBASE_PROJECT_ID=your-staging-project \
  --dart-define=STROYKA_STAGING_FIREBASE_API_KEY=your-staging-web-api-key \
  --dart-define=STROYKA_STAGING_FIREBASE_APP_ID=your-staging-web-app-id \
  --dart-define=STROYKA_STAGING_FIREBASE_SENDER_ID=your-staging-sender-id \
  --dart-define=STROYKA_STAGING_FIREBASE_AUTH_DOMAIN=your-staging-auth-domain \
  --dart-define=STROYKA_STAGING_FIREBASE_STORAGE_BUCKET=your-staging-storage-bucket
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
