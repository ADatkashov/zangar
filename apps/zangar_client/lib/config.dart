import 'package:zangar_identity/zangar_identity.dart';

/// Environment configuration. The DEV issuer is the default; override with
/// `--dart-define=ZANGAR_ISSUER=https://...` for another environment. Nothing secret lives here: the client is public.
class AppConfig {
  AppConfig._();

  static const devIssuer = 'https://zangar-identity-dev.onrender.com/realms/zangar-dev';
  static const issuer = String.fromEnvironment('ZANGAR_ISSUER', defaultValue: devIssuer);
  static const environmentLabel = String.fromEnvironment('ZANGAR_ENV', defaultValue: 'DEV');

  /// `zangar-client`, redirect `zangar://callback` (exactly as registered in the realm, no wildcard).
  static IdentityConfig identity() => IdentityConfig.forApp(IdentityApp.client, issuer: issuer);

  /// Home Services DEV origin (Render Free). Override with `--dart-define=ZANGAR_HOME_SERVICES_URL=https://...`; the deployed URL is
  /// printed by the Home Services Deploy workflow. Nothing secret here.
  static const homeServicesUrl = String.fromEnvironment('ZANGAR_HOME_SERVICES_URL', defaultValue: 'https://zangar-dev-home-services.onrender.com');

  /// Public OIDC discovery document: used to wake the free-tier Identity service before opening the browser.
  static Uri warmUpProbe() => Uri.parse('$issuer/.well-known/openid-configuration');
}
