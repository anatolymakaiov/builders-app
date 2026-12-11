# STROYKA service taxonomy (Phase 02)

The UK seed has **3 root categories, 25 subcategories and 363 individual
entries** (391 records total). The training root has **69 source-verified
qualifications**; two Ofqual end-point assessments are classified as
assessments, not counted as qualifications. Of the 69, 65 are from Ofqual,
three are Scottish SVQs and one is the NEBOSH construction qualification.

| Root | Subcategories | Individual entries |
| --- | ---: | ---: |
| Accounting & Tax | 5 | 53 |
| Legal Services & Advisory Support | 8 | 33 |
| Training & Certification | 12 | 277 |

Across all roots: 76 services, 12 administrative support entries, 108
courses, 69 qualifications, 25 assessments, 41 tests, 25 card application
assistance entries and seven card renewal assistance entries. These are
catalogue items, not listings, credentials, course bookings or accreditations.

## Structure and operation

The server is the source of truth for Android, iOS and Web. It stores the
root/subcategory/item hierarchy in `service_taxonomy`. Each record has an
immutable ID, parent/root references, English name, item type, aliases, active
flag and display order. Group headings carry EN/RU/UK/PL labels. Qualifications
store the awarding organisation and level; scheme and official code are
separate from level and used only when sourced. A source URL and ISO review
date travel with imported factual records. Old records can be inactive and
point to an active same-root/same-type replacement without deleting IDs.

Duplicate canonical names within a root/type and duplicate codes within a
code system are rejected, including concurrent approvals. Overlaps collapsed
into aliases include Sole Trader Accounting, Annual Tax Reporting, Tax
Document Preparation Assistance, Financial Record Organisation, Expense
Reporting, Year-end Accounting, Civil Claims, Employment Rights Advice and
Document Support. Related but distinct actions (e.g. preparation vs submission,
qualification vs assessment, card vs training) are separate on purpose.
Qualification pathways sharing a single regulator number use one record; search
aliases describe relevant pathways and are not qualification titles.

The shared Dart repository wraps authenticated callable browse/get/search and
proposal submission. The server searches normalized, case/diacritic-tolerant
prefixes starting on word boundaries in names, aliases, category translations
and codes (including compact Ofqual numbers). Optional root scope and cursor
are bound to the same indexed lookup. A composite index over lookup/rank
returns at most 31 records per query (30 results plus one lookahead). There is
no country-wide client download, fuzzy search or typo correction. Root page
caching is per UID, bounded and 30 seconds; other pages query the server.

Administrators can create categories and subcategories with localized labels
through `putServiceTaxonomyEntry`, with no client build. An active provider
may propose a name, category, explanation and optional HTTPS evidence link
through `proposeServiceTaxonomyEntry`. No request payload controls ownership
or status. Duplicate retries return the same private proposal; new proposals
are capped at five per provider/day. Only administrators can approve, merge
or reject pending requests. Approval writes the active catalogue entry, its
unique keys and the decision in one transaction. Merge references an existing
active leaf in the same root. A provider can read their own proposal; other
users cannot see it. Links are not fetched by the server.

`feature_flags/stroyka_services.catalogueEnabled` and
`catalogueProposalsEnabled` default off. Signed-in non-admin users can see
only active entries when enabled; inactive lookups are admin-only. This phase
adds no customer-facing route. Any future launch must apply the new composite
index, rules and Functions before enabling catalogue reads.

## Seed, validation and changes

From the canonical repository:

    node functions/service_taxonomy_seed.js --dry-run

The default command validates and counts the checked-in file without network
or Firebase credentials. Optional `--file=path/to/reviewed.json` validates a
different full seed. With a local Firestore emulator:

    FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 node functions/service_taxonomy_seed.js --project=demo-stroyka-taxonomy --dry-run
    FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 node functions/service_taxonomy_seed.js --project=demo-stroyka-taxonomy --apply

The CLI refuses production projects and non-local emulator hosts. The
database dry-run compares the seed to existing documents and checks conflicts,
including labels, hierarchy, source metadata, names and reference codes.
Only untouched entries with matching seed fingerprints can be updated by
later seeds. Administrator-edited or unlisted entries are preserved. Import
does not delete; set active to false and optionally specify a replacement.
Activate replacements before retiring records. Retire children before parents.
Each record is applied transactionally with a concurrent-edit check; if an
import is interrupted, review the remaining plan and rerun.

## Provenance and coverage

Research last checked **2026-12-10**. Individual evidence URLs are embedded
in the seed. No provider directory, course description, eligibility table,
fees, logos or full register are redistributed.

- [Ofqual register and download instructions (England and Northern Ireland)](https://www.gov.uk/find-a-regulated-qualification)
  and [official Qualifications CSV](https://downloads.find-a-qualification.services.ofqual.gov.uk/extracts/Qualifications.csv).
  Selected records were taken from the CSV's **Available to learners** status.
  The name, registered number, level and awarding organisation come from the
  same row. Titles have only whitespace normalization. This source does not
  assert current provider availability or eligibility for an individual.
  Source snapshot SHA-256:
  `ef4e0b71b1ee2419ae0c4dca6efc74a7b75ea21e45879b6252812bf2edc35b38`.
- [Qualifications Scotland Accreditation](https://accreditation.sqa.org.uk/),
  [Bricklaying SVQ](https://www.sqa.org.uk/sqa/65797.html) and
  [Carpentry and Joinery SVQs](https://www.sqa.org.uk/sqa/65886.html).
  [Qualifications Wales QiW](https://qualifications.wales/information-support/educators-centres/information-for-centres/qualifications-in-wales-database/)
  was reviewed as the source for Wales-specific designations; no separate Welsh
  approval is claimed for the seed Ofqual entries. The
  [Ofqual/CCEA API listing](https://www.api.gov.uk/ofqual/ofqual-register-of-regulated-qualifications-api/)
  explains coverage of England and Northern Ireland; qualification availability
  varies across the two jurisdictions.
- [CITB Construction Training Directory](https://my.citb.co.uk/),
  [CITB standards](https://www.citb.co.uk/delivering-training/standards-setting-body/about-standards-and-frameworks),
  [Site Safety Plus](https://www.citb.co.uk/delivering-training/site-safety-plus-ssp/scheme-rules)
  and [CITB HS&E](https://www.citb.co.uk/courses-tests/health-safety-and-environment-hse-test).
  [CSCS applications](https://www.cscs.uk.com/applying-for-cards/),
  [CSCS evidence by route](https://www.cscs.uk.com/applying-for-cards/evidence-to-upload-with-your-cscs-application/)
  and [CSCS Alliance](https://www.cscsgroup.co.uk/cscs-alliance-members/).
- [IPAF](https://www.ipaf.org/en/ipaf-training-courses),
  [PASMA](https://pasma.co.uk/training/),
  [CISRS centres and courses](https://cisrs.org.uk/training-centres/directory.html),
  [NOCN CPCS scheme](https://cpcs.nocn.org.uk/) and
  [CPCS category list](https://cpcs.nocn.org.uk/data/General_Downloads/CPCSCategoriesInformation-Jan26.pdf),
  [NPORS category and testing table](https://npors.com/wp-content/uploads/2024/10/NPORS-Training-Testing-Ratios-Oct23.pdf).
  Scheme/category codes are not qualification numbers.
- [HSE construction safety topics](https://www.hse.gov.uk/construction/safetytopics/index.htm),
  [HSE workplace first aid](https://www.hse.gov.uk/simple-health-safety/firstaid/first-aid-training.htm),
  [IOSH](https://iosh.com/qualifications-and-courses/course-calendar),
  [NEBOSH](https://nebosh.org.uk/qualifications/health-and-safety-management-for-construction-uk/),
  [ECS/JIB](https://www.ecscard.org.uk/card-types),
  [NET AM2](https://www.netservices.org.uk/am2/),
  [F-gas qualifications](https://www.gov.uk/guidance/qualifications-required-to-work-on-equipment-containing-f-gas),
  [EUSR SHEA](https://eusr.co.uk/shea-schemes/),
  [EUSR scheme search](https://eusr.co.uk/schemes-programmes/scheme-search/)
  and [England street works certificate codes](https://www.gov.uk/government/publications/street-works-qualifications-in-england/street-works-qualifications-in-england-guidance-for-operatives-and-supervisors).
  No implication that course attendance alone authorizes regulated work.

### Accounting and legal policy

These catalogue terms are not legal determinations or verification badges.
There is no universal requirement for professional membership. For instance,
[HMRC's accountancy guidance](https://www.gov.uk/guidance/money-laundering-regulations-accountancy-service-provider-registration)
explains when activity and business circumstances may create AML supervision
requirements, including for bookkeeping or tax support. Explicit
administrative-only services do not imply representation. Use the
[HMRC tax adviser registration checker](https://www.gov.uk/guidance/check-if-and-when-you-need-to-register-as-a-tax-adviser-with-hmrc)
for paid third-party interactions with HMRC; that registration is distinct
from professional membership and AML supervision. The
[Legal Services Act 2007, section 12](https://www.legislation.gov.uk/ukpga/2007/29/section/12)
distinguishes reserved activities in England and Wales. The
[government immigration adviser register](https://www.gov.uk/find-an-immigration-adviser/search-for-an-adviser)
sets out how to check adviser registration. Immigration information and
signposting is separate from individualized immigration advice.
`authorisation_required`, `activity_dependent` and
`administrative_only` inform the future moderation workflow, not provider
licensing decisions; review by activity and jurisdiction before publishing
providers against such entries.

## Limits and expansion

This is a curated UK catalogue, not a guarantee of all UK qualifications,
CSCS Alliance schemes, plant endorsements, regional equivalents or approved
centres. Some specialist and safety records describe generic training
topics and deliberately carry no award number or approval claim. Refresh
curated source rows and check suspensions, registration dates and scheme
changes before rollout. Expand Welsh, Scottish and Northern Irish coverage
with locally verified records and source terms. Use stale records as inactive
references rather than repurposing IDs. Add richer ranking/search infrastructure
only if bounded prefix search proves insufficient.
## Phase 07 administration

Use **Services Management > Categories / Service Catalogue**. Category and
subcategory headings require EN/RU/UK/PL labels. Supported icon keys are
`folder`, `accounting`, `legal`, `training`, `construction`, `business`,
and `safety`; missing icons use the default. Canonical leaf names and user
content are not translated. New entries are fetched dynamically; the client
root cache lives for up to 30 seconds per signed-in account.

An administrator can move a leaf between subcategories in the same root,
change aliases or adjust qualification metadata without changing its ID.
Entry IDs, types and root assignment remain stable. Retirement is soft;
merge by setting an active replacement of the same type, root and policy.
No chains, cycles, active children of retired headings or deletion of
referenced entries. Existing provider selection snapshots remain intact.
Public profiles resolve matches to the current canonical entry and dedupe
redirects; exact service search can look up the old index key without a
rewrite of every provider. Index a provider again when normal sync is needed.

Proposal decisions are auditable and notify the owner in their saved locale.
Reject/clarify requires a reason. Providers reply in their selected-services
workspace; clarification revisions never change the provider's basket.
An approved entry is added to the catalogue, not automatically to any
provider. Keep official reference URLs, codes and checked dates accurate.
