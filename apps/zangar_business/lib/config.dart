import 'package:zangar_identity/zangar_identity.dart';

/// Environment configuration. Nothing secret lives here: the app is a public OIDC client.
///
/// No environment defaults (audit P2-6): CI passes the DEV defines explicitly
/// (`ZANGAR_ISSUER`, `ZANGAR_ENV=DEV`, `ZANGAR_HOME_SERVICES_URL`, optionally `ZANGAR_BEAUTY_URL`); an unconfigured build
/// fails fast (empty issuer) or fails its API calls honestly (empty URL) instead of
/// silently talking to DEV.
class AppConfig {
  AppConfig._();

  static const issuer = String.fromEnvironment('ZANGAR_ISSUER');
  static const environmentLabel = String.fromEnvironment('ZANGAR_ENV');

  /// `zangar-business`, redirect `zangar-business://callback` (exactly as registered in the realm, no wildcard).
  static IdentityConfig identity() => IdentityConfig.forApp(IdentityApp.business, issuer: issuer);

  static const homeServicesUrl = String.fromEnvironment('ZANGAR_HOME_SERVICES_URL');

  /// Beauty service origin; empty (the default) means the Beauty workspace does not exist in this build.
  static const beautyUrl = String.fromEnvironment('ZANGAR_BEAUTY_URL');

  /// Deadline of one Home Services request. Generous because a sleeping Render Free instance
  /// may need about a minute to wake up.
  static const requestTimeout = Duration(seconds: 100);
}
