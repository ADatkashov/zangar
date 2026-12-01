import 'dart:convert';

class TokenSet {
  TokenSet({required this.accessToken, required this.refreshToken, required this.expiresAt, this.idToken});

  factory TokenSet.fromTokenResponse(Map<String, dynamic> j, DateTime now) {
    final access = j['access_token'];
    final refresh = j['refresh_token'];
    final expires = j['expires_in'];
    if (access is! String || refresh is! String || expires is! num) {
      throw FormatException('token response is missing access_token, refresh_token or expires_in');
    }
    return TokenSet(
      accessToken: access,
      refreshToken: refresh,
      idToken: j['id_token'] as String?,
      expiresAt: now.add(Duration(seconds: expires.toInt())),
    );
  }

  factory TokenSet.fromJson(Map<String, dynamic> j) => TokenSet(
        accessToken: j['a'] as String,
        refreshToken: j['r'] as String,
        idToken: j['i'] as String?,
        expiresAt: DateTime.fromMillisecondsSinceEpoch(j['e'] as int, isUtc: true),
      );

  final String accessToken;
  final String refreshToken;
  final String? idToken;
  final DateTime expiresAt;

  Map<String, dynamic> toJson() => {'a': accessToken, 'r': refreshToken, 'i': idToken, 'e': expiresAt.millisecondsSinceEpoch};

  bool isFresh(DateTime now, Duration skew) => now.add(skew).isBefore(expiresAt);
}

/// Claims of a JWT WITHOUT signature verification. Used only for tokens received directly from the token endpoint over TLS
/// (OIDC Core 3.1.3.7: signature check is optional there). Never use it to trust a token received from anyone else.
Map<String, dynamic> unverifiedClaims(String jwt) {
  final parts = jwt.split('.');
  if (parts.length != 3) throw FormatException('not a JWT');
  final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
  return json.decode(payload) as Map<String, dynamic>;
}
