# Gameble mobile apps

The iOS and Android apps are Hotwire Native shells around the Rails app. Every
screen is the web page, served by Rails. The shells add a native tab bar, the
navigation, sign-in through the system browser, push notifications, the share
sheet and haptics.

## How the apps talk to Rails

- **App detection.** The apps' user agent contains `Hotwire Native`, so
  `hotwire_native_app?` is true. The layout then marks `<html data-native-app>`,
  and leaves out the web tab bar. The web header and its back buttons stay;
  both apps hide their native app bar so the header is not doubled.
- The links at the right of the web header leave the current tab: a destination
  that belongs to a tab selects that tab, any other opens in a full-screen layer
  above the tabs, with a way back that closes it. Every screen coming back into
  view reads the header's values again.
- A link inside a screen to a destination that belongs to another tab selects
  that tab at its root (then opens the destination there) instead of stacking
  it in the current tab, so a tab never shows another tab's screen.
- **Path configuration.** `public/configurations/ios_v1.json` and
  `android_v1.json` say how each URL is shown. Each app also bundles a minimal
  copy for its first launch.
- **Bridge components** (`app/frontend/controllers/bridge/`). A component only
  loads in an app that declares it in its user agent, so the web is unchanged.
  - `sign-in`: the sign-in page asks the app to sign in in the system browser.
  - `push-permission`: the settings row that asks for notifications and
    registers the device token.
  - `share`: the share sheet for the friend invite link.
  - `balance`: the native bar shows the PiCoin balance on every market screen;
    an app without it shows none there.
  - `haptics`: a buzz on each card reveal, stronger for rarer cards.
- **`follows-address`** in the Android user agent says that the app comes back to
  the address a screen has now, not to the one it was opened at (Hotwire Native
  1.5). Only then does the server swap the market and trades tabs in place;
  older Android apps get a full visit.
- **Sign-in hand-off.** Google refuses OAuth inside web views, so the app opens
  `/:locale/native/sign-in/:state` in ASWebAuthenticationSession on iOS, or in
  a Custom Tab on Android. The player signs in there with Steam or Clerk, then
  taps "Back to the app". That redirects to `gameble://sign-in?ticket=…`, a
  ticket signed for two minutes and bound to the app's random state. The app
  posts ticket and state to `/:locale/native/session`, copies the session
  cookie into its web views, and reloads its tabs.
- **Push notifications.** Devices are stored in `accounts_push_devices`.
  `PushNotices` turns trade offers, counter-offers, accepted trades and friend
  requests into notifications through `action_push_native`. Signing out, or
  opening a session over another, forgets the device the session registered,
  and a ban drops the player's devices. A device the app has not confirmed for
  the lifetime of a session is no longer notified; the app confirms it daily.

## Server configuration

Set these environment variables in production. A platform without its keys
sends nothing.

| Variable | What |
| --- | --- |
| `APNS_KEY_ID`, `APNS_TEAM_ID` | The APNs auth key's id and the Apple team id |
| `APNS_ENCRYPTION_KEY` | The contents of the `.p8` APNs auth key |
| `APNS_TOPIC` | The iOS bundle id (default `net.gameble.app`) |
| `APNS_DEVELOPMENT` | `on` to push to apps built from Xcode |
| `FCM_PROJECT_ID` | The Firebase project id |
| `FCM_SERVICE_ACCOUNT` | The Firebase service account JSON |

## iOS

1. Install [XcodeGen](https://github.com/yonaskolb/XcodeGen) and run
   `xcodegen generate` in `mobile/ios`, then open `Gameble.xcodeproj`.
2. Set your team under Signing & Capabilities. Push Notifications is already
   declared in `Gameble.entitlements`.
3. Debug builds load `http://localhost:3000`, release builds load
   `https://gameble.net` (`GAMEBLE_ROOT_URL` in `project.yml`).

## Android

1. Open `mobile/android` in Android Studio, or build with `./gradlew assembleDebug`.
2. Create a Firebase project with the Android app `net.gameble.app`, and put
   its `google-services.json` in `mobile/android/app/`.
3. Debug builds load `http://10.0.2.2:3000` (the host from the emulator),
   release builds load `https://gameble.net`. The CI build
   (`.github/workflows/android.yml`) points at `https://test.gameble.net`.
4. In debug builds, five quick taps in the top-left corner show a panel with
   the Hotwire and WebView logs, which can be copied.

## App icons

`node script/pixel_art/app_icons.mjs` draws both apps' icons from the gold G of
the pixel art export, on the apps' dark ground. It also gives iOS the tab icons
and the wordmark from Android's vector drawables.

## Not done yet

- Launch screens.
- Linking another sign-in method from the settings still runs Clerk inside
  the web view, where Google refuses it.
- A rotated FCM token is only sent again when the player turns notifications
  on again.
- The iOS shell has not run on a device yet.
