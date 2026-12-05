import 'package:zangar_identity/zangar_identity.dart';

/// Environment configuration. Nothing secret lives here: the app is a public OIDC client.
class AppConfig {
  AppConfig._();

  static const devIssuer = 'https://zangar-identity-dev.onrender.com/realms/zangar-dev';
  static const issuer = String.fromEnvironment('ZANGAR_ISSUER', defaultValue: devIssuer);
  static const environmentLabel = String.fromEnvironment('ZANGAR_ENV', defaultValue: 'DEV');

  /// `zangar-business`, redirect `zangar-business://callback` (exactly as registered in the realm, no wildcard).
  static IdentityConfig identity() => IdentityConfig.forApp(IdentityApp.business, issuer: issuer);

  static const homeServicesUrl = String.fromEnvironment('ZANGAR_HOME_SERVICES_URL', defaultValue: 'https://zangar-dev-home-services.onrender.com');
}
