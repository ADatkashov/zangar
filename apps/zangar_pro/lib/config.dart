import 'package:zangar_identity/zangar_identity.dart';

/// Environment configuration. Nothing secret lives here: the app is a public OIDC client.
///
/// No environment defaults (audit P2-6): CI passes the DEV defines explicitly
/// (`ZANGAR_ISSUER`, `ZANGAR_ENV=DEV`, `ZANGAR_HOME_SERVICES_URL`); an unconfigured build
/// fails fast (empty issuer) or fails its API calls honestly (empty URL) instead of
/// silently talking to DEV.
class AppConfig {
  AppConfig._();

  static const issuer = String.fromEnvironment('ZANGAR_ISSUER');
  static const environmentLabel = String.fromEnvironment('ZANGAR_ENV');

  /// The version shown in the profile: the Flutter build passes pubspec.yaml's (or `--build-name`).
  static const version = String.fromEnvironment('FLUTTER_BUILD_NAME', defaultValue: '1.0.0');

  /// `zangar-pro`, redirect `zangar-pro://callback` (exactly as registered in the realm, no wildcard).
  static IdentityConfig identity() => IdentityConfig.forApp(IdentityApp.pro, issuer: issuer);

  /// Public OIDC discovery document: probed before the first phone-code request so a sleeping Identity wakes up first.
  static Uri? warmUpProbe() => issuer.isEmpty ? null : Uri.parse('$issuer/.well-known/openid-configuration');

  static const homeServicesUrl = String.fromEnvironment('ZANGAR_HOME_SERVICES_URL');

  /// Empty in builds without the Beauty domain: the app is then Home Services only.
  static const beautyUrl = String.fromEnvironment('ZANGAR_BEAUTY_URL');
}
