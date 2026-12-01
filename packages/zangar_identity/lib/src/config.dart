/// The four ZANGAR applications. Each one has its OWN OIDC client: never share a client id between apps or between
/// mobile and web.
enum IdentityApp {
  client('zangar-client', 'zangar'),
  business('zangar-business', 'zangar-business'),
  pro('zangar-pro', 'zangar-pro'),
  control('zangar-control', 'zangar-control');

  const IdentityApp(this.clientId, this.redirectScheme);
  final String clientId;
  final String redirectScheme;
}

/// Public-client configuration. There is intentionally NO client secret field: a mobile app cannot keep a secret.
class IdentityConfig {
  IdentityConfig({
    required this.issuer,
    required this.clientId,
    required this.redirectUri,
    this.scopes = const ['openid'],
    this.expirySkew = const Duration(seconds: 30),
  }) {
    final u = Uri.parse(issuer);
    if (!u.hasScheme || u.host.isEmpty) throw ArgumentError('issuer must be an absolute URL');
    if (u.scheme != 'https' && u.host != 'localhost' && u.host != '127.0.0.1') {
      throw ArgumentError('issuer must use https outside localhost');
    }
    if (redirectUri.contains('*')) throw ArgumentError('wildcard redirect URIs are not allowed');
  }

  /// Standard per-app configuration. [issuer] example: https://id.example/realms/zangar-dev
  factory IdentityConfig.forApp(IdentityApp app, {required String issuer}) => IdentityConfig(
        issuer: issuer,
        clientId: app.clientId,
        redirectUri: '${app.redirectScheme}://callback',
      );

  final String issuer;
  final String clientId;
  final String redirectUri;
  final List<String> scopes;

  /// Access tokens are refreshed this long before they expire.
  final Duration expirySkew;

  Uri get authorizationEndpoint => Uri.parse('$issuer/protocol/openid-connect/auth');
  Uri get tokenEndpoint => Uri.parse('$issuer/protocol/openid-connect/token');
  Uri get logoutEndpoint => Uri.parse('$issuer/protocol/openid-connect/logout');
  String get callbackScheme => Uri.parse(redirectUri).scheme;
}
