# STROYKA master QA coverage matrix

QA 02 baseline: `041f12b5a1f60fc66842d8bb77ef54ded1db7a5c`. Source inventory:
`lib/screens/`, `lib/web_app/{pages,portrait,admin}/`, `lib/services/`,
`functions/index.js` and the tracked Firestore and Storage rules. The
[business parity audit](../lib/web_app/audit/business_parity_matrix.md) explains
UI differences; it is not test evidence.

## Reading the matrix

W = Worker; E = Employer; P = Service Provider; A = Administrator.
A/I/D/Pt = Android/iOS/Desktop Web/Portrait Web. In all status columns,
`P` = PARTIAL, `N` = NOT TESTED, `-` = NOT APPLICABLE. A shared passing VM
widget test earns at most PARTIAL for a native platform. `UI` = unit/widget
evidence only; `DB` = real emulator persistence; `R` = emulator Rules;
`Fn` = direct callable/backend tests or local Functions HTTP, as specified;
`Mock` = external provider fixture. PASS applies only to the named tested
scope. FAIL = confirmed test failure; BLOCKED = an identified dependency.
A build does not earn coverage. Test references are stem names in
`test/` or `functions/test/`.

| Feature / user actions | Roles | A | I | D | Pt | Backend | Persistence | Security | Cross | Evidence | Existing tests | Missing E2E and manual checks | Result |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Email login, verification, resume/discard and logout | All | P | P | P | P | P | P | P | N | Fn/R: Draft rules; identity lookup | auth_session_gate, registration_lifecycle, registration_identity_lookup, qa/registration_smoke | Verify email link in reset/resume; relaunch after cancellation | PARTIAL |
| Worker registration, legal consent and final profile | W | P | P | P | N | P | N | P | N | Fn/R: Draft and identity validation; final completion unproven | registration_wizard_steps, registration_lifecycle, qa/registration_smoke | Apply consent, verify email, finish profile and recover restart | PARTIAL |
| Employer registration, phone, legal and final profile | E | P | P | P | N | P | N | P | N | Fn/R: Role and draft checks; phone UI not covered | registration_lifecycle, registration_identity_lookup, qa/registration_smoke | Complete phone via test codes; decline legal and retry | PARTIAL |
| Provider separate registration and workspace routing | P | P | P | P | P | P | P | P | P | Fn/R: Provider role and owner document; self-promotion denied; QA02-N01 and QA02-X01 verify native sign-in and shared workspace | service_provider_routing, service_provider_foundation, qa/registration_smoke | Verification edge and registration restart on device | PARTIAL |
| Google, Facebook, Apple, provider fallback and biometrics | W/E | P | P | - | - | N | N | N | N | Limited state contracts; no live provider | social_auth_service, auth_social_presentation, auth_fallback_social_registration | OS OAuth, revocation, App Store install and biometric fallback | PARTIAL |
| Password recovery and password changes | All | P | P | P | P | P | P | P | N | QA02-W03 requests a local reset, rejects the old password and accepts the new password through the Web UI | password_recovery_navigation, portrait_web_auth, qa/password_reset_e2e | Portrait reset, expired links, signed-in session changes, and real delivery | PARTIAL |
| Linked account switch and session lock | W/E | P | P | P | P | P | N | P | N | Fn/R: Linked identity and rejection rules | multi_account_identity, account_linking, account_switch_shell_gate | Two signed-in identities; stale cache and logout independence | PARTIAL |
| Account deletion, moderation hold and recovery | All | N | N | N | N | P | N | P | N | Fn/R: Held/deleted reads denied in projections | profile_rules, profile_projections | Undo/retry and data retention with synthetic accounts | PARTIAL |
| Worker profile/history/references and contact privacy | W/E | P | P | P | P | P | N | P | N | Fn/R: Safe projection, role and owner rules | safe_profile_service, profile_rules, profile_projections | Profile edit -> relaunch -> counterpart view | PARTIAL |
| Employer profile, company branding and contact updates | W/E | P | P | P | P | P | N | P | N | R: Protected fields; live profile-media precedence in UI | web_company_branding, portrait_employer_presentation, profile_rules | Change branding, open existing job on second session | PARTIAL |
| Provider profile editing, completion and publication | P/A | P | P | P | P | P | P | P | P | Fn/R: Real workspace and projection writes; QA02-X01 persists Web draft across both native clients | service_provider_workspace, service_admin, qa/provider_handoff | Complete four steps, publish with Admin and relaunch | PARTIAL |
| Profile images, portfolio and permissions | All | P | P | P | P | P | N | P | N | R/Fn: Storage ownership; derivative contract | image_gallery_navigation, web_media_pipeline, service_provider_foundation | Native picker, upload interruption and moderation | PARTIAL |
| Qualifications, permits and taxonomy aliases | W/E/P | P | P | P | P | P | N | P | N | Fn/R: Catalogue provenance and curated updates | trade_standardization, service_taxonomy | View uploaded qualification on another client | PARTIAL |
| Availability and unavailability, invites and assignment-driven state | W/E | P | P | P | P | P | N | P | N | Fn/R: Private owner writes and effective-state calculations | worker_availability, worker_unavailability_rules, effective_worker_availability | Update dated interval across sessions and conflict flow | PARTIAL |
| Jobs list, detail, search/sort/filter, date and radius | W/E | P | P | P | P | P | N | N | N | Fn: Vacancy state, matching contract | job_matching_service, job_open_for_hiring, vacancy_state | Publish on Web, discover on native; no-results and retry | PARTIAL |
| UMap, location, clustering and map job details | W/E | N | N | P | P | N | N | N | N | Map parity audited; no live tiles/location proof | web_portrait_layout, jobs_map_parity source audit | Denied location, map tap and card synchronization | PARTIAL |
| Saved jobs and job-search subscriptions | W | P | P | P | P | P | N | P | N | R: Existing paths; end-user persistence unproven | mobile_jobs_refresh, profile_rules | Save across clients; delivery and unsubscribe | PARTIAL |
| Vacancy create/edit, import, moderation and media | E/A | P | P | P | P | P | N | P | N | Fn/R: Moderation and taxonomy-related contracts | employer_mobile_refinement, employer_vacancy_ai, vacancy_state | Publish/edit/cancel, attachments and moderation rejection | PARTIAL |
| Sites, normalized addresses, linked jobs and reports | E | P | P | P | P | P | P | P | N | R/Fn/DB: Sites permissions, linking and normalization | sites_rules, site_normalization, web_site_form, web_sites_link | Create/edit/link; compare site with job after restart | PARTIAL |
| Single applications, status and duplicate prevention | W/E | P | P | P | P | P | N | P | N | R: Access rules and snapshot policy | worker_job_application_status, application_job_data_policy, mobile_offer_rules | Submit on Android; employer reads Web after restart | PARTIAL |
| Teams, membership and team applications | W/E | P | P | P | P | P | N | P | N | R: Member rules; not a multi-client journey | profile_rules, test references from application status | Team creation/invite/leave, team application and member selection | PARTIAL |
| Smart Offer prefill, details, hours and changes | W/E | P | P | P | P | P | N | P | N | R: Offer schema validation | make_offer_dialog, offer_prefill_service, mobile_offer_rules, web_offer_snapshot | Send and read complete snapshot on both accounts | PARTIAL |
| Offer acceptance, capacity and assignment transactions | W/E | P | P | P | P | P | P | P | N | R/Fn/DB: Assignment lifecycle and capacity consistency | mobile_offer_service, site_assignments, vacancy_state | Two workers accept final slot concurrently through UI | PARTIAL |
| Workforce dashboards, conflicts and staffing reports | E | N | N | P | P | P | N | N | N | Fn: Assignment-driven computations | workforce_planning_service, web_workforce_page | Staff, start/finish, move/reassign and permission failure | PARTIAL |
| Candidate Search and Talent Pool | E | N | N | P | P | P | N | P | N | R/Fn: Field allowlist and entitled employer access | web_talent_service, talent_rules, employer_entitlements | Search/filter, save/tag and revoke entitlement mid-session | PARTIAL |
| Opportunities and vacancy invitations | W/E | P | P | P | P | P | P | P | N | R/Fn/DB: Participants, lifecycle and auto-close | vacancy_invitations, vacancy_invitation_rules, web_opportunities_page | Invite multiple, decline/accept, cross-session updates | PARTIAL |
| Chats, text, typing, reply, edit, forward and delete | W/E | P | P | P | P | P | P | FAIL | P | QA02-X03 verifies native send/reply and Chrome history; message bodies are participant-scoped but parent chat preview read is not | mobile_chat_title, web_chat_presentation, profile_rules, qa/chat_handoff | Restrict parent chat reads; verify edit, forward, delete, pagination and unread convergence | PARTIAL |
| Photo/video chat messages, gallery and downloads | W/E | P | P | P | P | P | N | P | N | Fn/R: Metadata/normalization and ownership tests | web_image_service, web_image_derivative, chat_media_gallery_layout | Mixed albums, HEIC, slow upload and signed URL expiry | PARTIAL |
| Audio messages, waveform/playback and permission | W/E | P | P | P | P | N | N | N | N | Widget/presentation only | web_chat_presentation, chat_attachment_data | Microphone and speaker on physical devices; audio between clients | PARTIAL |
| File attachments, support tickets and Admin Inbox | All | P | P | P | P | P | N | P | N | R: Existing file paths/security, not two-way delivery | chat_attachment_data, web_media_pipeline, admin_operations_page | Picker, failed upload, attachment-only support reply | PARTIAL |
| Unread chat/message counts and read-state convergence | W/E/A | P | P | P | P | P | N | P | N | R: Read markers and rules partially exercised | web_chat_presentation, profile_rules | Unread increments and read reset across concurrent clients | PARTIAL |
| Worker and Employer calendar, week/day and events | W/E | P | P | P | P | P | P | P | P | R/DB: QA02-W01 verifies owner-only event persistence; QA02-X02 verifies a Worker event across Web, Android and iOS | worker_calendar_rules, site_event_rules, mobile_calendar_view, web_calendar_page, qa/calendar_persistence | Time zones, process restart, delete, reminders and Employer cross-platform scheduling | PARTIAL |
| Reminders, export, .ics and device calendar | W/E | P | P | P | P | P | N | N | N | Fn: Schedule tests; external delivery absent | operational_reminders, operational_calendar, calendar_export | System permission, DST, notifications/background scheduling | PARTIAL |
| Worker Ask STROYKA text, microphone and intent | W | P | P | - | - | P | N | N | N | Fn/Mock: Intent/date parsing; mock audio | ask_stroyka_service, ask_stroyka_intent, ask_stroyka_voice | Device audio and localized multi-turn workflow; no paid request | PARTIAL |
| Employer field dictation, AI vacancy draft and voice editing | E | P | P | - | - | P | N | N | N | Fn/Mock: Schema validation and prompt fixtures | employer_vacancy_voice, employer_vacancy_ai | Physical microphone, cancellation and confirmations | PARTIAL |
| Services catalogue, cumulative selections and missing requests | P/A | P | P | P | P | P | P | P | N | Fn/DB/R: Idempotent import, proposals and owner/admin boundaries | service_taxonomy, service_taxonomy_repository, service_admin | Multi-category selection and clarification across sessions | PARTIAL |
| Provider directory and service/geographic search | W/E/P | P | P | P | P | P | P | P | N | Fn/DB/R: Verified search data, owner/public projection separation | service_directory, service_provider_foundation | User-driven search across role clients and location permission | PARTIAL |
| Sponsored ranking, boosts and eligibility expiry | W/E/P/A | P | P | P | P | P | P | N | N | Fn/DB: Published/eligible profile and expiry checks | service_directory, service_admin, service_billing | Upgrade/expire then confirm ranking with separate viewer | PARTIAL |
| Reviews, moderation, responses and ratings | W/E/P/A | P | P | P | P | P | P | P | N | Fn/DB/R: Published-only aggregate and role checks | service_reviews, review_eligibility, service_review_views | Review/report/clarify/publish from three independent accounts | PARTIAL |
| Provider statistics and privacy | P | P | P | P | P | P | P | P | N | Fn/DB/R: Entitlement, interaction dedup and privacy | service_reviews, service_admin | Profile views/contact interactions across clients; expiry gates | PARTIAL |
| Employer Billing, vacancy limits, GoCardless | E/A | P | P | P | P | P | N | N | N | Fn/Mock: Contract and entitlement/cap limits; no real mandate | employer_entitlements, gocardless_state, billing_status_date | Simulated paid, retry, cancel and downgrade in UI | PARTIAL |
| Provider Billing, entitlements, native checkout boundary | P/A | P | P | P | P | P | P | N | N | Fn/Mock/DB: Confirmed mock payment, pending and enforcement | service_billing, service_billing_panel | Real external Sandbox intentionally excluded; test full mock UI chain | PARTIAL |
| Admin Command Center, providers, operations and analytics | A | N | N | P | P | P | P | P | N | Fn/DB/R: Admin/role and audits tested locally | admin_directory, admin_analytics, service_admin, web_service_management | Enable synthetic admin, verify queue workflow and no escalation | PARTIAL |
| Notifications, navigation and native push | All | P | P | P | P | P | N | N | N | Fn: Reminder calculators; OS delivery not exercised | operational_reminders, auth_session_gate, web layout tests | Push token registration/background and deep links on hardware | PARTIAL |
| Localization, persisted language and responsive controls | All | P | P | P | P | - | N | - | N | Widget state/local preference only | mobile_localization, service_provider_workspace, web_portrait_layout | Switch four locales during forms and after restart | PARTIAL |
| Security and privacy, Firestore/Storage | All | P | P | P | P | P | P | P | N | R/DB: Actual Rules; separate principals, roles, writes, media | profile_rules, mobile_offer_rules, talent_rules, service_provider_foundation | Product-level unauthorized retry and recovery on real SDK sessions | PARTIAL |

The 46 areas above are not 46 E2E cases. Existing full user journeys through
installed apps before QA 01: none found. Existing in-process workflows using
emulator data cover provider admin integration, storage security, offers,
assignments and billing with a mock provider. Browser test counts overlap the
Flutter widget suite; they are executions, not distinct coverage. The lone
`test_web/web_auth_entry_test.dart` is stale relative to the current email-only
entry and is not in either measured baseline. It was not silently counted.

QA 01 smoke evidence, rerun in QA 02: PASS for Web Worker/Employer registration through legal
onboarding and server draft readback after a new sign-in; PASS for Provider
registration and private account persistence; PASS for authenticated Provider
workspace at 390, 430, 768 and 1440 px. PASS for REST owner access and outsider
denials. Full role onboarding and broad multi-user journeys remain unverified.
The 46 rows above use the QA 02 regression evidence and conservative UI
status; individual E2E assertions and remaining gaps are recorded in the
[QA 02 execution report](stroyka_e2e_qa02_report.md). A passing sub-scenario
does not make the entire feature row PASS.
