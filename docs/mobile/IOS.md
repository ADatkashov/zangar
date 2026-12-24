# iOS support: configuration and status

Owner actions (Apple, Firebase, App Store Connect): [IOS_OWNER_ACTIONS.md](IOS_OWNER_ACTIONS.md).

## Configuration
| App | DEV bundle id | PROD bundle id | OIDC callback scheme |
|---|---|---|---|
| ZANGAR (Client) | `kz.zangar.client.dev` | `kz.zangar.client` | `zangar` |
| ZANGAR Business | `kz.zangar.business.dev` | `kz.zangar.business` | `zangar-business` |
| ZANGAR Pro | `kz.zangar.pro.dev` | `kz.zangar.pro` | `zangar-pro` |
| ZANGAR Control | `kz.zangar.control.dev` | `kz.zangar.control` | `zangar-control` |

- iOS 15.5 minimum (MapLibre), iPhone only. Plugins through Swift Package Manager (Flutter adds CocoaPods only for plugins without it).
- Environment: `ios/Flutter/Environment.xcconfig` holds the DEV bundle id; CI writes the uncommitted `Signing.xcconfig` (signing, PROD id). Backend URLs are the same `--dart-define` values as Android.
- Version: `pubspec.yaml`; TestFlight build number is assigned by CI.
- Icons and launch screen are rendered from the brand marks the in-app splash screens draw; the Android launcher icons now use the same artwork.
- Localizations ru/kk/en, including the permission texts (`ios/Runner/*.lproj/InfoPlist.strings`).
- Permissions: camera, photos, location while in use. Background mode: remote notifications. Encryption: exempt (HTTPS only).
- Push: FCM over APNs. Needs `ios/Runner/GoogleService-Info.plist` (optional at build time; without it push is off) and the APNs key in Firebase. The backend accepts platform `ios` from Home Services migration V80.
- Maps: KUNDE Maps SDK (MapLibre), consumed unchanged.
- The Keychain is cleared on the first launch after an install, matching Android where uninstall removes the session.
- Sign-in: native phone OTP (ADR-009) with the Keycloak sheet (`ASWebAuthenticationSession`) for browser flows. PROD needs Universal Links, as it needs App Links on Android.

## CI/CD
- `ios.yml`: unsigned release build and simulator launch (light and dark, screenshots) for affected apps.
- `ios-testflight-dev.yml`: internal-only TestFlight upload after the app pipeline, Architecture Gate and Secret Scan pass on main.
- `ios-testflight-prod.yml`: manual, approval-gated, TestFlight only. Nothing submits to the public App Store.

## Status (2026-12-24)
Evidence: `iOS build` run 51665701727 on PR #927 (head 49d96eb, macos-26): unsigned release device build, simulator build, install and launch in light and dark; screenshots are the run's `zangar-<app>-ios-simulator` artifacts (30 days).

| App | Unsigned release build | Simulator launch (first screen) | Signed IPA | TestFlight | Push on device | Verified on iPhone |
|---|---|---|---|---|---|---|
| Client | passed | passed (welcome) | no (Apple secrets missing) | no | no (no Firebase iOS config) | no |
| Business | passed | passed (sign-in) | no | no | no | no |
| Pro | passed | passed (sign-in) | no | no | no | no |
| Control | passed | passed (sign-in) | no | no | no | no |

Not verified on iOS: anything behind sign-in, OTP round trip, camera, gallery, location, maps, share, swipe back and keyboard by touch. Visual parity with the owner references has not been compared on iOS; no screen status changes from this work.

Open for the owner: the app icons are derived from each app's splash mark (Control: its shield), while the Pro and Control sign-in screens show a different Z logo. Say which mark should be the icon if not these.
