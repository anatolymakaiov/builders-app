# Native Services Sandbox testing (Build 30)

The store-distributed builds synchronize subscription access and save a plan
preference. They do not open external checkout. Authorized testers may sign in
to https://www.stroyka.uk independently and complete the existing Sandbox setup.
Return to the app and open Billing; status is refreshed on resume and on demand.

For direct native hosted-checkout testing, connect a development device and run
from this repository (with the existing development signing configuration):

```sh
flutter devices
flutter run --debug -d DEVICE_ID --dart-define=STROYKA_INTERNAL_SERVICES_SANDBOX=true
```

This mode is debug-only and must not be uploaded to either store. The backend
still requires an authorized Sandbox tester account and the checkout URL must
be on `pay-sandbox.gocardless.com`. Use Sandbox bank details only. Select a plan,
accept the trial and renewal terms, complete hosted setup, then return to the
app. Billing refreshes on resume; publication eligibility is determined by the
server. A preference alone does not activate a subscription.

Do not consume an existing tester's remaining trial during automated checks.
