import 'dart:convert';

import 'package:http/http.dart' as http;

/// Where a marketing deep link leads, as the server reports it.
class DeepLinkTarget {
  const DeepLinkTarget({required this.code, required this.target, this.targetRef, required this.vertical, this.city,
      this.campaignId, required this.source, required this.medium});

  final String code;

  /// `home`, `category`, `service`, `promo` or `partner_signup`; a later server may name others.
  final String target;
  final String? targetRef;
  final String vertical;
  final String? city;
  final String? campaignId;
  final String source;
  final String medium;

  factory DeepLinkTarget.fromJson(Map<String, dynamic> j) {
    final utm = j['utm'] as Map<String, dynamic>;
    return DeepLinkTarget(
      code: j['code'] as String,
      target: j['target'] as String,
      targetRef: j['targetRef'] as String?,
      vertical: j['vertical'] as String,
      city: j['city'] as String?,
      campaignId: j['campaignId'] as String?,
      source: utm['source'] as String,
      medium: utm['medium'] as String,
    );
  }
}

/// The deep link calls of Home Services. [send] carries the session of a signed-in user and sends a guest's requests without one.
class DeepLinkApi {
  const DeepLinkApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 100)});

  final String baseUrl;
  final Future<http.Response> Function(http.BaseRequest Function() build) send;
  final Duration timeout;

  /// Null when the link does not resolve (unknown, expired, switched off) or the answer cannot be read.
  Future<DeepLinkTarget?> resolve(String code) async {
    try {
      final res = await send(() => http.Request('GET', Uri.parse('$baseUrl/api/v1/links/$code'))).timeout(timeout);
      if (res.statusCode != 200) return null;
      return DeepLinkTarget.fromJson(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
    } on Object {
      return null; // offline or an unexpected answer: the app simply stays where it is
    }
  }

  /// Anonymous counter. [platform] is `android` or `ios`. A failure is not reported to anyone.
  Future<void> reportOpen(String code, String platform) =>
      _post('/api/v1/links/$code/events', {'kind': 'open', 'platform': platform});

  /// The signed-in customer's source of arrival (`/me/marketing/attribution`); never call it for a guest.
  Future<void> attribute(DeepLinkTarget link) => _post('/api/v1/me/marketing/attribution',
      {'source': link.source, 'medium': link.medium, 'campaign': ?link.campaignId});

  Future<void> _post(String path, Map<String, String> body) async {
    try {
      await send(() => http.Request('POST', Uri.parse('$baseUrl$path'))
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(body)).timeout(timeout);
    } on Object {
      // best effort
    }
  }
}
