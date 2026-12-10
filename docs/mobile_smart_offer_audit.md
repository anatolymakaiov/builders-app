# Mobile Smart Offer audit

## Before

The Application Details screen (single and team) and the Worker Profile
screen used the same `MakeOfferDialog`, but each separately serialized and
sent the result. The dialog required a date, a time, street, city and country.
It prefilled address, trade, work format, rate, duration, weekly hours,
schedule and available work times. Candidate requirements and document text
were copied into first-day requirements. Description was empty, the form
assumed UK for a missing country, and start date/time and work start were
separate values that could diverge.

Offers are nested snapshots in `applications/{id}.offer`, not vacancies or
invitations. Firestore application rules check participant/owner access and do
not require any nested offer term. There is no offer-creation Function.
Existing rules are participant-scoped, not an employer-only offer state
machine. No backend authorization policy or rule was changed.

## After: field-by-field

`Vacancy` means the linked job document, `Site` means the linked same-employer
site, and `Application` means the existing application snapshot. Where a field
has several names, known legacy aliases are read. Text copied into an existing
offer field remains editable before send and readable by existing Web clients.

| Offer field | Source / prefilled | Editable | Required / validation | When absent |
| --- | --- | --- | --- | --- |
| Employer, vacancy and application reference | Yes: signed-in UID and current application/job linkage | No | Yes: client transaction reads linked documents and checks ownership and status; existing rules enforce access | Cannot send |
| Company name and vacancy title | Yes, when stored: Vacancy, then Application | No | No; labels are not identifiers | Omitted |
| Candidate and selected team workers | Yes: Application identity and worker name; employer selects team workers from that application | No for single; team selection only | Yes: linked recipients and active safe public profiles; selected workers must fit capacity | Cannot send without a valid recipient |
| Trade / role | Yes: Vacancy canonical role/trade/title, then Application trade/title; taxonomy canonicalizes known aliases | Yes | No | Blank |
| Street, extra address lines, city, county, postcode, country, address/location | Yes: operational Vacancy address with linked Site fallback and legacy Application fields | Yes | No; postcode lookup validates its own input, optional manual address can be partial | Keeps known parts only, no default country or company/home address |
| Pay amount | Yes: Vacancy `rate`, then Application `rate` / `jobRate` | Yes | No; if supplied, finite positive number; hidden for negotiable work | Blank |
| Work format, pay unit and currency | Yes when known: `jobType` (`hourly`/`price`/`negotiable`) encodes hourly/project/negotiable; GBP is the existing vacancy contract | Work format and rate editable; no independent unit/currency in current model | No; supported format options only | Mobile leaves format blank if unknown, no rate conversion |
| Start date | Yes: Vacancy date, then linked Site date if not already past | Yes | Yes: form and snapshot serialization; today/future, or original historical vacancy date for an existing ongoing job | Clear required-date message, no write |
| Work start and end times | Yes if supplied as structured `workStartTime` / `workEndTime` | Yes, wheel picker with clear | No; existing same-day end-after-start check if both supplied | Blank; start renders as date only and calendar export is all-day |
| Hours per week | Yes: `weeklyHours` | Yes | No; existing text contract | Blank |
| Hours per day, working days, schedule, shift | Yes if structured values exist: merged into `schedule` | Yes | No; existing text contract | Blank |
| Duration / work period | Yes: Vacancy `duration`, Application `duration` / `jobDuration` | Yes | No; existing text contract | Blank |
| Expected end date | Yes if stored: Vacancy expected end and linked Site expected finish labelled separately in description | Yes | No; preserves explicit dates, no duration calculation | Omitted |
| Tools, equipment and PPE | Yes where stored in structured fields or Vacancy requirements/documents | Yes, in first-day requirements | No | Omitted |
| CSCS, certificates, qualifications, licences, permits | Yes where provided by Vacancy/Site requirements or documents; never read as candidate credentials | Yes, in first-day requirements | No | Omitted |
| First-day instructions, induction and induction time | Yes if supplied, in first-day requirements (no text extraction or new schema) | Yes | No | Omitted |
| Description, responsibilities, additional instructions | Yes: Vacancy description plus explicit responsibilities and additional information | Yes | No | Blank |
| Offer deadline | No; not a Vacancy deadline | Yes, date and time with clear action | No; if supplied, requires both parts and must be future | Blank, no expiry notice |

Current vacancy creation forms persist description, responsibilities, candidate
requirements and required documents as text. They do not collect separate
tools, schedule/shift, induction, qualification or independent currency/unit
fields. Existing structured operational values are used when present; no new
values are derived from text. A Site project finish is not a worker end date.

## Outcome and compatibility

- Single worker: Application > Make Offer > Review > Send if a date is
  present. Otherwise select the date on the review before sending. Team offers
  still require selecting eligible recipients, with no second confirmation.
- The transaction re-reads the same application and vacancy, checks capacity
  without reserving it, and replaces the offer snapshot once. It never updates
  the vacancy at send time. Acceptance still owns slot accounting and assignment
  creation. Assignments retain their existing planning-date inputs from
  Vacancy/Site rather than changing to negotiated offer dates in this task.
- Mobile sent/received views show the saved terms, not the current vacancy.
  Existing timestamp, display and address aliases are retained for old offers
  and Web readers. Web form/layout, Firestore rules, Functions runtime,
  notifications and acceptance contracts were not redesigned.
