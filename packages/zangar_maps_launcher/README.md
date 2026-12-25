# zangar_maps_launcher

Opens a backend destination in an installed navigator (2GIS, Google Maps, Яндекс Карты, Яндекс Навигатор, Apple Maps) through
public deep links. In-app maps and coordinate picking stay on ZANGAR Maps (ADR-010). No provider SDK, API or key.

## Rules

- Only coordinates go to a provider. The address is copied to the clipboard on the user's tap, never put in a link.
- No coordinates (missing, unpaired, out of range, not finite, 0/0) means no link: copy the address instead.
- No ETA or distance is computed. The navigator builds the route from the phone's position; ZANGAR asks no permission for it.
- The launch is external, so the ZANGAR screen stays as it was.

## Use

```dart
MapsScope(launcher: MapsLauncher(store: settingsStore), child: app)   // once, above the Navigator
MapActionButtons(latitude: o.latitude, longitude: o.longitude, address: o.address)
const NavigatorPreferenceTile()                                        // settings
```

A full map provider can later replace `MapsLauncher` in `MapsScope` without changing screens.

## Platform setup

- Android `<queries>`: VIEW intents for `dgis`, `google.navigation`, `yandexmaps`, `yandexnavi`, `https`.
- iOS `LSApplicationQueriesSchemes`: `dgis`, `comgooglemaps`, `yandexmaps`, `yandexnavi`, `maps`.

## Provider conditions (checked 2026-12-24)

- **Яндекс Карты / Навигатор:** links without an access-key signature open the app only 5 times per device per 24 h; after that
  Yandex shows a page asking the developer to get a key
  ([Maps](https://yandex.ru/dev/yandex-apps-launch/maps/doc/concepts/yandexmaps-commercial-use.html),
  [Navigator](https://yandex.ru/dev/yandex-apps-launch/navigator/doc/concepts/navigator-commercial-use.html)).
  Getting a key is an owner action; a private key must not ship inside an app, so signing belongs on the backend.
- Yandex Maps [service terms](https://yandex.ru/legal/maps_termsofuse/) 4.6 limit the service data to personal non-commercial
  use; whether staff use of the Pro/Business/Control apps is covered needs legal review.
- **2GIS:** [deeplinks](https://help.2gis.ru/question/razrabotchikam-zapusk-ideystviya-vmobilnom-prilozhenii-cherez-deeplink).
- **Google:** [Maps URLs](https://developers.google.com/maps/documentation/urls/get-started) need no API key.
- **Apple:** `maps.apple.com` links; the current documented unified format needs iOS 18.4+, so the older `daddr`/`ll` form is used.
- Destination-only `rtext=~lat,lon` for Яндекс Карты and the Apple legacy form are not on a current official page: check them
  on real devices.
- Provider logos are not bundled (trademarks); the sheet draws neutral marks in each service's colour.
