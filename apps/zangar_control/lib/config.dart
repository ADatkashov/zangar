import 'package:zangar_identity/zangar_identity.dart';

/// Environment configuration. Nothing secret lives here: the app is a public OIDC client.
class AppConfig {
  AppConfig._();

  static const devIssuer = 'https://zangar-identity-dev.onrender.com/realms/zangar-dev';
  static const issuer = String.fromEnvironment('ZANGAR_ISSUER', defaultValue: devIssuer);
  static const environmentLabel = String.fromEnvironment('ZANGAR_ENV', defaultValue: 'DEV');

  /// `zangar-control`, redirect `zangar-control://callback`; the Control token carries the `zangar-control-api` audience and the `control` role (password + TOTP in the system browser).
  static IdentityConfig identity() => IdentityConfig.forApp(IdentityApp.control, issuer: issuer);

  static const homeServicesUrl = String.fromEnvironment('ZANGAR_HOME_SERVICES_URL', defaultValue: 'https://zangar-dev-home-services.onrender.com');
}
