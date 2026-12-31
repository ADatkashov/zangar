import 'package:zangar_identity/zangar_identity.dart';

/// Environment configuration. Nothing secret lives here: the app is a public OIDC client.
///
/// No environment defaults (audit P2-6): CI passes the DEV defines explicitly
/// (`ZANGAR_ISSUER`, `ZANGAR_ENV=DEV`, `ZANGAR_HOME_SERVICES_URL`); an unconfigured build
/// fails fast (empty issuer) or fails its API calls honestly (empty URL) instead of
/// silently talking to DEV.
class AppConfig {
  /// City whose public catalog fills a picker when the operator chose none.
  static const defaultCity = 'almaty'; // hardcode-ok: the one default, used only until the operator picks a city

  AppConfig._();

  static const issuer = String.fromEnvironment('ZANGAR_ISSUER');
  static const environmentLabel = String.fromEnvironment('ZANGAR_ENV');

  /// `zangar-control`, redirect `zangar-control://callback`; the Control token carries the `zangar-control-api` audience and the `control` role (password + TOTP in the system browser).
  static IdentityConfig identity() => IdentityConfig.forApp(IdentityApp.control, issuer: issuer);

  static const homeServicesUrl = String.fromEnvironment('ZANGAR_HOME_SERVICES_URL');

  /// Beauty service origin of the phone build; empty (the default) means no Beauty direction. The web console does
  /// not use it: its BFF holds the upstream address.
  static const beautyUrl = String.fromEnvironment('ZANGAR_BEAUTY_URL');

  /// Feature-flags service origin of the phone build; empty means no Feature Flags section. Web uses the BFF.
  static const flagsUrl = String.fromEnvironment('ZANGAR_FLAGS_URL');
}
