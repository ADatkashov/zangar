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

  /// `zangar-control`, redirect `zangar-control://callback`; the Control token carries the `zangar-control-api` audience and the `control` role (password + TOTP in the system browser).
  static IdentityConfig identity() => IdentityConfig.forApp(IdentityApp.control, issuer: issuer);

  static const homeServicesUrl = String.fromEnvironment('ZANGAR_HOME_SERVICES_URL');

  /// Android only: the service that owns the shard registry. Optional; empty shows the registry as not connected.
  /// The web console asks its own origin instead (BFF `ZANGAR_FEATURE_FLAGS_URL`).
  static const featureFlagsUrl = String.fromEnvironment('ZANGAR_FEATURE_FLAGS_URL');
}
