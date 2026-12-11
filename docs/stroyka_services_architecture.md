# STROYKA Services architecture

## Phase 07: unified Services Management and release gates

The existing Web Admin Command Center now has one Services Management
workspace. Read callables return bounded pages and explicit field allowlists;
counts are server-side Firestore aggregations. The administrator's active
`users` record is checked server-side. Mutations recheck it inside their
transactions and record an audit entry. There is no new login or generic
admin write grant.

- `service_admin_audit` records profile publication, listing and Sponsored
  holds, catalogue changes, proposal decisions, media and complaint decisions.
  Billing and review actions retain their separate audit collections.
- Publication checks the submitted profile revision. A listing hold wins over
  enrolment and payments, does not cancel a contract and does not erase the
  draft, historical reviews, images or statistics. A Sponsored hold does not
  block organic listings or change ratings.
- `authorizedServices` is a private provider map of canonical service IDs to
  expiry timestamps. Only services explicitly marked `authorisation_required`
  require an individual, time-limited admin decision; a redirected service
  must have the same policy and retains a check against its destination ID.
  Registration, ordinary advertising contacts and unregulated services do
  not require any membership or badge. Moderators must also review free-text
  descriptions and claims against the applicable policy.
- Media approval copies only selected, previously normalized private JPEGs
  into a separate server-owned namespace, with new object IDs and no public
  storage token. Removal or replacement of an original removes its rendition
  from the manifest in the same Firestore transaction. The checked image
  callable still enforces visibility, entitlement and media limits.
- Provider complaints exclude reporter identifiers from the payload, even for
  normal admin handling. Notes may contain details a reporter typed; do not
  copy them into public responses. Grade or price changes do not influence
  review moderation.

See [admin guide](stroyka_services_admin_guide.md) and the
[release checklist](stroyka_services_release_checklist.md) for the exact
release scope and conditions. There is no change to existing employment
ratings, Employer plans, or store billing.

## Phase 06: subscriptions and entitlements

See the [isolated Sandbox billing contract](stroyka_services_billing.md)
for plans, checkout, grants, Mobile policy boundaries and rollout blockers.

## Phase 05: reviews and provider statistics

See the [review publication policy and operating notes](stroyka_services_review_policy.md)
for lifecycle, abuse safeguards, privacy, event definitions and rollout checks.
Services does not write employment ratings or review records.

## Phase 04: directory and discovery

Services is available in the signed-in Worker and Employer's own profile.
Mobile opens an in-app route; desktop and portrait Web use the same catalogue,
results and detail widgets. `catalogueEnabled` and `publicDirectoryEnabled`
must both be true. This phase does not enable them in production.

- The private `service_provider_directory_index` contains coverage/service
  keys, expiry and the public town's centroid, not a home point. Firestore
  queries combine 0.5-degree coverage cells (or the online key) with canonical
  service/ancestor or provider-name keys. They read indexed matches with
  bounded fan-out, then apply exact great-circle distance, current grants,
  delivery, language and catalogue relevance. No UK-wide account collection
  scan. Queries above 360 candidates ask the user to refine the scope.
  Keyset pagination returns 16 unique results at a time and binds the cursor
  to the caller and filters. Each page rechecks current availability.
- Local order: sponsored first, shortest straight-line distance, normalized
  name, stable provider ID. UK-wide online order: sponsored first, then
  normalized name and ID; no distance is invented. Rating never changes rank.
- A server-owned grant requires `status: "active"`, `listing: true` and
  `listingExpiresAt` (plus optional `listingStartsAt`). Sponsorship additionally
  requires `featured: true` and `featuredExpiresAt` (optional
  `featuredStartsAt`). Gallery display requires `gallery: true` and
  `galleryExpiresAt`. None of these rights are written by discovery or
  derived from an Employer plan, price or draft. For local/staging tests use
  isolated, explicit fixture grants. No production grant, payment or automatic
  migration is created. Existing listings, if introduced later, must be indexed
  by the server when their grants are provisioned.
- Provider geography comes only from a named settlement found through
  Postcodes.io (OS Open Names for Great Britain). Ambiguous or unresolved
  provider settlements do not qualify for the local search; UK online is
  unaffected. UK postcode origin search uses the existing Postcodes.io path,
  including Northern Ireland postcodes. Search-origin coordinates are only
  request data, not persisted; the server cache stores public settlement
  centroids only. Distances are approximate and are not driving distances.
- Details and approved, independently stored public photo renditions are
  served through role- and grant-checked callables. No private draft original,
  source address, reviewer account, entitlement, or storage token is returned.
  Photos and published reviews are shown only when moderated records exist.
  Contact action hooks expose only provider ID and action type; phase 04 does
  not record contact events. Reports create a private, rate-limited queue;
  direct writes and reads from client accounts are denied.

## Phase 03: provider workspace

- `providerOnboardingEnabled` and `catalogueEnabled` in
  `feature_flags/stroyka_services` must both be true to enter the workspace.
  They default to off. Proposals retain the separate
  `catalogueProposalsEnabled` flag. Do not enable in production in this phase.
- A server transaction provisions a distinct provider identity from Firebase
  Auth. It never converts a Worker/Employer profile or finalized employment
  registration. The seven onboarding steps use a versioned private workspace;
  category browsing, global search and individual removal all use the same
  deduplicated service-ID basket. Neither service selection nor photo custody
  depends on a subscription. Technical caps protect Firestore and image storage.
- A verified sign-in email is required to complete onboarding. Public business
  contacts are opt-in; at least one usable method is required. Professional
  details and Companies House number are optional and do not confer a badge.
  The public projection excludes street address, full postcode and private notes.
- Visibility can be hidden or submitted for review. A provider cannot
  self-publish. Subscription preview, reviews and billing placeholders make
  no charges or entitlement changes.
- Photos use a server-owned namespace `service_provider_private_media`.
  The server validates and normalizes JPEGs, drops metadata and returns bytes
  to the owner without a shareable token. Metadata and object reads are scoped
  to the same Firebase UID. Public photo renditions and gallery entitlement
  policy belong to later phases, not to the private draft storage.

## Phase 01: identity and trust boundaries

Services introduces the distinct Firebase account role `service_provider`.
The authoritative value is `users/{uid}.role`, not a label, a draft, a
client parameter, a profile type or a payment. Services retains existing
Firebase Auth. Each provider UID is separate from any Worker or Employer UID
owned by the same person. Do not convert an employment UID to a provider:
existing applications, media, assignments and commercial history belong to
that identity. Clients cannot create a provider role or reassign a provider's
role; there is deliberately no provider provisioning callable in Phase 01.

The shared session resolver routes a provider before existing legal,
registration and profile flows. Native, Desktop Web and Portrait Web show a
localized disabled state with sign-out. Neither employment shell mounts.
Account linking/switching for providers is disabled. There is no registration
choice, directory listing, customer-facing Services feature or charge.
`feature_flags/stroyka_services.publicDirectoryEnabled` gates individual
projection reads, defaults to false and is separate from future onboarding.

## Data contracts

| Path | Contract and authority |
| --- | --- |
| `users/{uid}` | Existing private identity and authoritative role/lifecycle. Providers can read their own identity but cannot update or delete it from a client in this phase. |
| `service_provider_accounts/{uid}` | Private record: providerId, providerType, displayName, bio, serviceIds, location, publicationState, and optional entitlementRef/reviewSummaryRef. An active owner can edit draft name/bio only. Creation, deletion, role, type, services, location, moderation, publication and references are server controlled. Credentials and Firebase Auth metadata stay in their existing stores. |
| `service_provider_public_profiles/{uid}` | Server-generated allowlist of display name, bio, type, service IDs and optional general area. Individual reads require an active, published provider and the server flag. Hold, unpublish or deletion immediately blocks reads and triggers projection cleanup. Public writes and lists are denied. No entitlement, review, identity or billing references. |
| `service_provider_entitlements/{uid}` | Reserved server-only Services billing state. A reference conveys no entitlement. |
| `service_provider_review_summaries/{uid}` | Reserved server-only aggregate. Later phases project a limited summary, never raw moderation or customer records. |
| Storage: `service_provider_drafts/{uid}/logo/logo` | Active draft owner only, single 5 MiB PNG/JPEG/WebP. No list permission. The legacy catch-all excludes this namespace and `service_provider_public_media`. Later publication must inspect bytes, re-encode/strip image metadata and publish a distinct rendition; never reuse a private file URL or download token. |

Provider types are descriptors, not privileges: `individual_specialist`,
`independent_adviser`, `administrative_assistant`, `self_employed`,
`sole_trader`, `limited_company`, `training_organisation`, `other`.
Service IDs are stable catalog keys, not employment trades or translated
labels. Publication moves through draft, pending, published or suspended.
Public area is a town/city, country code and optional UK outward district
(e.g. M1), not a full postcode, street or coordinate. Later publication must
review display text for accidentally disclosed personal information.

## Existing systems and reuse

- **Auth, registration and routing:** Firebase Auth, multi-account UID
  separation and the existing shared session resolver. Keep current
  email/phone checks for employment and use a dedicated registration policy
  for Services. Do not trust role values from Auth provider metadata.
- **Profiles, rules and Functions:** reuse the SafeProfileService allowlist
  projection pattern, not its employment collections. Providers are excluded
  from Candidate Search, Talent Pool, applications, vacancy publishing,
  Sites/Workforce and legacy admin capabilities. Guard both Firestore rules
  and callables that use the Admin SDK.
- **Billing:** reuse server-side GoCardless reconciliation and idempotency
  patterns, not Employer plans, vacancy quotas or mandate ownership
  assumptions. No billing migration, entitlement reuse or charge in Phase 01.
- **Reviews and Admin Command Center:** reuse moderation queue/report patterns
  and auditable decisions. Establish Services review eligibility from a real
  service relationship, check linked-account conflicts and compute aggregates
  on the server. Add distinct admin permissions later.
- **Geolocation and localization:** reuse postcode lookup and distance
  primitives for generalized areas rather than residential coordinates.
  Reuse EN/RU/UK/PL ARBs for labels, not stable IDs, professions or user
  content. Web retains its existing language behavior in this phase.

## Seven-phase plan

1. **Foundation:** reserve role, isolate data, introduce closed routes,
   protection rules, server projection and emulator tests.
2. **Catalog and onboarding:** define stable service IDs with translated
   labels and jurisdiction metadata. Use existing Auth with server-controlled
   provider provisioning, Services terms, draft resume and UID isolation.
3. **Workspace and moderation:** add profile editing, opt-in public contact
   fields, sanitized media preview, auditable publish/unpublish and reports.
   Introduce narrowly scoped compliance decisions for regulated activities.
4. **Discovery:** flag-controlled Mobile and Web directory/detail routes,
   eligible-only search, general location coverage, bounded queries and
   pagination. Validate search, geographic privacy and visibility.
5. **Enquiries and reviews:** consent and abuse controls, Services enquiries
   outside employment chat/offers, review eligibility, aggregated ratings
   and a dispute workflow.
6. **Commercial entitlement:** distinct Service product IDs, explicit billing
   consent, tested idempotent webhooks, grace/cancellation and server-side
   entitlement enforcement. Never trust client payment/receipt state.
7. **Admin and rollout:** scoped admin operations and audit history,
   retention/privacy checks, staging regression matrix, gradual flags and
   rollback. Activate only after compatible clients and backend are verified.

Company registration, professional membership/accreditation and separate
verification of public advertising contact details are not universal entry
conditions. No verification badge is awarded for signing up. Independent
advisers and assistants remain eligible. Where authorization is legally
required, gate only the specific activity or protected title. Validate that
policy for the relevant market before enabling regulated listings.

## Future release checklist

No backfill or provisioning is required for Phase 01. Before deploying these
Storage rules, verify the rules service agent can read the default Firestore
database and budget for rule lookups. See [Firebase's cross-service rules
documentation](https://firebase.google.com/docs/storage/security/rules-conditions).
Existing legacy media permissions are not a template for private Services
assets. Do not expose provider upload URLs as directory images.
