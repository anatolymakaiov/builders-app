# iOS Facebook login (Build 26)

Firebase's native generic OAuth provider rejects `facebook.com` with a fatal error. Do not use `signInWithProvider(FacebookAuthProvider())` on iOS. The native Meta SDK performs Limited Login with a hashed nonce; Firebase receives the ID token and original nonce, or the classic access credential if returned by Meta.

An authorized release operator must configure the existing Meta app for the exact iOS bundle ID `com.makaiov.builderjob`, and create the ignored file `ios/Flutter/Facebook.local.xcconfig`:

```xcconfig
STROYKA_FACEBOOK_APP_ID = <existing Meta App ID>
STROYKA_FACEBOOK_CLIENT_TOKEN = <existing Meta Client Token>
STROYKA_FACEBOOK_URL_SCHEME = fb$(STROYKA_FACEBOOK_APP_ID)
```

Use the Meta App Dashboard for these client values. Never use the Meta App Secret in a client build or commit credentials. Confirm the Firebase Facebook provider uses the same Meta app and its authorized OAuth redirect URI. The matching `fb<App ID>` callback is routed through the existing iOS scene lifecycle. Without valid native configuration, the app returns a recoverable sign-in error before starting Meta Login.

Without the local configuration, the URL scheme is bundle-specific and inactive for Facebook. Do not ship the bare `fb` scheme, which App Store Connect rejects.

Verify on a physical iPhone: login and registration for each role, cancellation, existing-account collision, account switching, and callback handling. Also verify Google, Apple and email login. Source and credential tests alone do not establish that Facebook login works on a device.
