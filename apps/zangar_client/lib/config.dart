import 'package:zangar_identity/zangar_identity.dart';

/// Environment configuration. Nothing secret lives here: the client is public.
///
/// No environment defaults (audit P2-6): a build without explicit defines must not silently
/// talk to DEV. CI passes `--dart-define=ZANGAR_ISSUER=... --dart-define=ZANGAR_ENV=DEV
/// --dart-define=ZANGAR_HOME_SERVICES_URL=...`; an empty issuer fails fast in
/// `IdentityConfig` and an empty Home Services URL fails every API call honestly.
class AppConfig {
  AppConfig._();

  static const issuer = String.fromEnvironment('ZANGAR_ISSUER');
  static const environmentLabel = String.fromEnvironment('ZANGAR_ENV');

  /// The version shown in "About the app": set by the Flutter build from pubspec.yaml.
  static const version = String.fromEnvironment('FLUTTER_BUILD_NAME', defaultValue: '1.0.0');

  /// `zangar-client`, redirect `zangar://callback` (exactly as registered in the realm, no wildcard).
  /// Name and phone scopes: a salon sees the client's name and masked phone for the client's own bookings.
  static const scopes = ['openid', 'zangar-profile', 'zangar-phone'];

  static IdentityConfig identity() => IdentityConfig(
        issuer: issuer,
        clientId: IdentityApp.client.clientId,
        redirectUri: '${IdentityApp.client.redirectScheme}://callback',
        scopes: scopes,
      );

  /// Home Services origin, from `--dart-define=ZANGAR_HOME_SERVICES_URL=https://...` (CI passes the
  /// DEV origin explicitly; the deployed URL is printed by the Home Services Deploy workflow).
  /// Empty in an unconfigured build — API calls then fail honestly instead of hitting DEV.
  /// Beauty service origin; empty (the default) means this build has no Beauty direction.
  static const beautyUrl = String.fromEnvironment('ZANGAR_BEAUTY_URL');

  static const homeServicesUrl = String.fromEnvironment('ZANGAR_HOME_SERVICES_URL');

  /// Public OIDC discovery document: used to wake the free-tier Identity service before opening the browser.
  static Uri warmUpProbe() => Uri.parse('$issuer/.well-known/openid-configuration');
}
