# STROYKA Services administrator guide

Use your existing active Admin Command Center account. **Services Management**
has ten sections. Do not use the Firebase Console for routine moderation;
the workflow validates current state and records an audit entry.

| Section | Workflow |
| --- | --- |
| Services Overview | Use Firestore totals for registered accounts, profiles marked published, listing holds, open proposals/reviews/complaints, active leaves and in-term plan rights. Active subscriptions counts actual Sandbox paid coverage only, not test or promotional grants. Published is a profile status, not a count of currently payable or searchable profiles. |
| Service Providers | Browse/filter by publication state or listing hold, or search by UID or normalized name prefix. Inspect the consented public contacts and selected services. Publish the current submitted revision only after content review. Open a row's grant or photos action to manage that provider. |
| Categories | Browse to the parent; create headings with all four labels, order and a supported icon. Retire children before a heading. |
| Service Catalogue | Browse or search names, aliases or codes; edit the entry. Use a stable ID. Merging retires the old entry and sets an active replacement ID; never delete a referenced entry. |
| Service Requests | Check the source and suggested category. Approve a validated entry in that root, merge to a matching entry, reject with a reason, or ask for information. The owner can reply in the catalogue workspace. They must add the approved entry to their own selection. |
| Reviews & Moderation | Switch between pending, published, reported, rejected and removed. Approve, reject, clarify, remove or dismiss using the existing controls. Apply the same policy to positive and negative feedback and do not present a review as proof of a verified sale. |
| Subscription Plans | Basic GBP 19, Professional GBP 39 and Featured GBP 79 by default. New prices or supported benefits create an audited revision for future agreements. Existing snapshots remain intact. A lower tier cannot acquire a higher tier's features. |
| Subscriptions | Inspect recorded status, plan, expiry, next plan and Sandbox indicator. Give or revoke time-limited test, promotional or complimentary access; the server refuses conflicting payment state. The read API omits external resource references and payment details. |
| Featured Listings | Inspect Featured grants and relevant service coverage. Pause or restore Sponsored treatment independently of the provider's organic listing or reviews. |
| Reports & Complaints | Open a provider complaint or jump to review-abuse cases. Resolve or dismiss with a reason; separate a report from a commercial suspension. Reporter IDs stay private. |

## Moderation boundaries

- Verify relevant credentials and permitted scope only for entries with
  `authorisation_required`; then record an expiry and meaningful reason
  under **Authorize regulated service**. Use the actual regulator's register,
  for example [IAA guidance](https://www.gov.uk/government/publications/iaa-adviser-registration-explained/iaa-adviser-registration-explained).
  Do not collect identity, tax or financial documents by default, apply a
  universal accreditation, or claim independent advisers are unqualified
  because of their business structure. Do not add a contact-verified badge.
- Open each photo with the preview icon before selecting it. Publishing
  applies the complete checked set (up to 1 logo, 1 cover and 24 gallery
  photos). An empty approved set unpublishes the photos. Originals remain
  private. Cover and gallery are visible only when entitled.
- Follow the [UK CMA's guidance for review publishers](https://www.gov.uk/government/publications/fake-reviews/short-guide-for-businesses-publishing-consumer-reviews-and-complying-with-consumer-protection-law).
  Investigate suspected fabricated or incentivised reviews, private details and
  impersonation. Record reasons and treat a negative but genuine review the
  same as a positive one. Keep evidence out of public notes.
- A suspension is not a cancellation. Leave user data intact. If resolving a
  complaint requires a listing hold, record both actions. There is no banking
  data or reporter identity in this workspace. Keep audit and operational
  access limited to authorized staff.
