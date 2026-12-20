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

For an iPhone, use the attached Flutter debug session for the manual test. The
development build uses the existing app identifier and can replace the installed
TestFlight build. Do not uninstall the app or clear its data to prepare the test.
An iPhone must be connected, trusted and unlocked when launching the debug app.

To verify the native consent, launch and return path without making a payment
request or using a real trial:

```sh
flutter test --no-pub --dart-define=STROYKA_INTERNAL_SERVICES_SANDBOX=true \
  test/service_billing_panel_test.dart \
  --plain-name 'native debug Sandbox starts checkout and refreshes on return'
```

Do not consume an existing tester's remaining trial during automated checks.
