# STROYKA Services architecture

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
