# STROYKA Services review policy and operating notes

## What appears publicly

Workers and Employers with a verified sign-in email can review a service they
personally received from an eligible listed provider. They must confirm their
genuine experience and that the review was not incentivised. STROYKA does not
take evidence of an external purchase by default: checking the email and
moderating the text do not verify the transaction. The public page explains
this in English, Russian, Ukrainian and Polish.

Fake, incentivised, irrelevant or abusive posts and disclosed private or
confidential information are not allowed. Do not request legal, tax, finance,
identity or other documents in a routine clarification. Ask for non-sensitive
facts only. Providers cannot approve, remove or change a review or score.
Positive and negative reviews use the same standards and chronological public
ordering. Payment, sponsorship and rating do not change review eligibility or
moderation priority. Never reject a genuine review because it is unfavourable.

New posts and responses are pending. Edits leave the last approved version and
rating unchanged until a replacement is approved. Rejected edits do not hide
the existing review. Removed reviews are excluded. Public projection and rating
sum/count update atomically. The display does not invent a rating from zero
reviews and does not disclose reviewer UID, email or account details.

## Investigation and safeguards

- Reviewers, providers and readers can flag eligible public content. The
  separate Admin queue has pending items and reports, plus a published view
  for proactive review and removal without a prior complaint. Decisions require
  an active Admin role, the version under review, and a policy reason and note
  on rejection or removal. Changes and actor are kept in a server-only audit.
- To investigate, request clarification without publishing it. The author can
  use their notice to amend and resubmit. Providers can amend a response from
  Reviews. Existing published versions remain visible during clarification
  unless an administrator removes them for an applicable policy reason.
- One review per provider and login identity; known linked accounts and the
  same verified email cannot multiply reviews. Matching review text for the
  same provider is blocked across accounts. Review edits, responses and reports
  have daily quotas. New/revised content cannot bypass human approval.
- Independent users may still collude or use different accounts and text.
  This phase is not automated transaction verification, a compliance opinion,
  or a guarantee all abuse is detected. Before rollout an operator must assess
  the directory's risk, assign moderation responsibility, decide response and
  retention targets, monitor patterns (including coordinated campaigns), and
  review policy and processes as volumes and abuse change.

References: [CMA208 and its publishing guide](https://www.gov.uk/government/publications/fake-reviews)
and [DMCC Act Schedule 20, paragraph 13](https://www.legislation.gov.uk/ukpga/2024/13/schedule/20/paragraph/13).

## Statistics and privacy

Professional and Featured get the same aggregate-only statistics; Basic does
not collect or display them. Entitlement must be active on every read and
event. A successful public-profile read counts as a view; contact link
activation counts only after a qualifying same-day view and only for a
currently published contact. Provider management views and known linked
self-views do not count. No contact action is a completed call, delivered
email, sale or confirmed commercial relationship.

At most one event of each type per viewer, provider and UTC day, and at most 45
counted events per viewer per day. Daily dedup/quota records contain only short
lived, server-private derived keys and expiry/counter values; no raw visitor
UID, name, role, contact, private location or per-visitor analytics is
returned to providers. Expiry uses Firestore TTL. All time reads one cumulative
document; 7/30 days read only the corresponding daily count documents.
No entitlement is provisioned or changed in this phase.
