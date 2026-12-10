# Mobile localization

## Architecture

The Android/iOS entry point registers Flutter's Material, Widgets and Cupertino
delegates plus the generated `AppLocalizations` delegate. English is explicit;
the OS locale does not select the first language. Web installs none of these
delegates and the shared mobile text helper falls back to English there.

A single `MobileLocale` owns the locale, keeping the navigator, active routes
and form state in place. Local secure storage uses separate account and guest
keys. An already loaded profile can supply a previous explicit Settings
choice; it is never fetched separately or written back to Firestore. A guest
choice carries into onboarding, never into an unrelated established account.
The same selector appears on the left edge of each own-profile header, at
sign-in and in account settings. The four circular flags are painted locally;
the dropdown shows autonyms, the active checkmark, and an accessible label.

## Scope and source audit

There are 1,017 shared keys across en, ru, uk and pl. The migration touches
30 mobile screen source files, with shared widgets covering additional dialogs
and panels. Worker coverage includes Jobs, applications, invitations, offers,
chats, teams, calendar, availability and profile. Employer coverage includes
the market and own vacancy flows, posting/editing, applicants, candidate
profiles, offers, chats, calendar, company profile and billing. Authentication,
onboarding and common settings also use the catalogs.

Not translated: vacancy and profession data, names, addresses, chat messages,
entered event titles, uploaded filenames, qualifications/certificate names,
amounts, times and contract/catalog identifiers. Keep data values and all
Firestore statuses unchanged; localize the label at render time.

Known remaining English:

- Admin-only dashboard and linked admin tooling are outside Worker/Employer
  scope. Talent, workforce planning and the site-management workspace are Web
  surfaces and were not migrated.
- The legally versioned consent documents and their document-language control
  remain separate from the app preference. Firebase/OS permission dialogs and
  email/SMS verification templates are not controlled by these catalogs.
- Notification rows translate known default titles by structured type only.
  Custom titles, message bodies, historical content, remote pushes and emails
  are untouched. No migration or backend deployment is required.
- Dynamic Ask STROYKA responses and transcripts are untouched. Some raw
  Firebase/provider/billing exceptions, historic composite snapshot text and
  less common admin moderation, calendar subtype and profile detail labels
  still use source English. Do not describe coverage as exhaustive.

## Glossary

| English | Russian | Ukrainian | Polish |
| --- | --- | --- | --- |
| Applications | Заявки | Заявки | Zgłoszenia |
| Make offer | Предложить работу | Запропонувати роботу | Złóż ofertę |
| Apply | Подать заявку | Подати заявку | Aplikuj |
| Calendar | Календарь | Календар | Kalendarz |
| Profile | Профиль | Профіль | Profil |
| Team | Бригада | Бригада | Zespół |

## Development rule

Every new Worker/Employer mobile UI string must be added to all four catalogs.
Use ARB placeholders and ICU plurals for dynamic parameters; pass original
values, not translated copies. Do not concatenate localized fragments or use
localized labels as enum/filter keys. This applies to AI Vacancy Creation,
STROYKA Services, and future screens. Regenerate with `flutter gen-l10n`, check
catalog parity and narrow layouts, and run `flutter test`.
