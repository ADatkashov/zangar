import 'package:zangar_identity/zangar_identity.dart';

/// Environment configuration. Nothing secret lives here: the client is public.
///
/// No environment defaults (audit P2-6): a build without explicit defines must not silently
/// talk to DEV. CI passes `--dart-define=ZANGAR_ISSUER=... --dart-define=ZANGAR_ENV=DEV
/// --dart-define=ZANGAR_HOME_SERVICES_URL=...`; an empty issuer fails fast in
/// `IdentityConfig` and an empty Home Services URL fails every API call honestly.
class AppConfig {
  AppConfig._();

  /// The DEV realm issuer, for explicit `--dart-define=ZANGAR_ISSUER=...` builds (CI does this).
  static const devIssuer = 'https://zangar-identity-dev.onrender.com/realms/zangar-dev';
  static const issuer = String.fromEnvironment('ZANGAR_ISSUER');
  static const environmentLabel = String.fromEnvironment('ZANGAR_ENV');

  /// The version shown in "About the app": set by the Flutter build from pubspec.yaml.
  static const version = String.fromEnvironment('FLUTTER_BUILD_NAME', defaultValue: '1.0.0');

  /// `zangar-client`, redirect `zangar://callback` (exactly as registered in the realm, no wildcard).
  static IdentityConfig identity() => IdentityConfig.forApp(IdentityApp.client, issuer: issuer);

  /// Home Services origin, from `--dart-define=ZANGAR_HOME_SERVICES_URL=https://...` (CI passes the
  /// DEV origin explicitly; the deployed URL is printed by the Home Services Deploy workflow).
  /// Empty in an unconfigured build — API calls then fail honestly instead of hitting DEV.
  static const homeServicesUrl = String.fromEnvironment('ZANGAR_HOME_SERVICES_URL');

  /// Public OIDC discovery document: used to wake the free-tier Identity service before opening the browser.
  static Uri warmUpProbe() => Uri.parse('$issuer/.well-known/openid-configuration');
}
