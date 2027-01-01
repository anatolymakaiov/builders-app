# STROYKA 1.0.0 (45) | Interface handoff

Baseline: c0f1ffe4ad298a1ae1aa297e245048bf9857e904, local tag stroyka-ui-before-c0f1ffe.
The uncommitted native project configuration was kept in place, outside the UI commit.

## Coverage

[Registry](stroyka_ui45.csv) groups Dart UI classes, controls, actions, host
methods, navigation calls and conditional bindings by source. Local means
direct edits; shared means shared theme/component coverage or an unchanged
supporting file, not a visual test. Counts are source occurrences, not distinct
user journeys. Of 403 non-State declarations in the baseline UI inventory, 68
end in Screen or Page. Sheets, dynamic workspaces and tabs are not counted as
additional pages. The class count is a naming-based estimate.

A before/after Dart AST comparison matched each original entry including
callback expressions, conditional ancestors and route call names. This covers
177 files and 1,749 on* bindings after excluding color scheme properties. It
cannot prove runtime reachability, permissions, layout or data parity.

## Implementation checklist

- [x] Shared mobile and browser component themes, paper grid, typography, contrast, control states, navigation.
- [x] Welcome, authentication, registration, legal, recovery, account selection and settings: themes, inputs, surfaces and actions.
- [x] Worker and Employer: feed, saved jobs, map, job detail, filters, applications, offers, teams, calendars, profiles and editing.
- [x] Provider: catalogue, workspace, requests, clients, archive, published profile, gallery, reviews and plan surfaces.
- [x] Shared chat lists, media, conversations, notification states and admin UI through shared components and local styles.
- [x] Web shell, desktop panels, portrait shell and toolbar; existing breakpoints and navigation retained.

## Verification boundary

- 213 focused Flutter tests in 28 files, including compact worker cards, profile
  locale changes, service chat actions, reviews, billing, responsive layouts,
  calendar, galleries and authentication. No external payments performed.
- Local release Web entry rendered at 390, 768 and 1440. Hosting version 45
  verified via www.stroyka.uk/version.json.
- [ ] Device acceptance: authentication for all roles, language changes,
  switching accounts and editing with keyboard open, uploads and image zoom.
- [ ] Live workflows: job posting, filters, map, applications and negotiations;
  team assignment and calendar; unread counts, notifications, forward, document
  open, swipe actions, archiving, restore, delete and review decisions.
- [ ] Authorized sandbox checkout, cancellation, change plan, entitlement and
  publication sync; do not test by changing a real subscription.
- [ ] Verify internal store delivery and availability separately from signing.
