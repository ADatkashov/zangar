import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

/// One customer support request as returned to Control. The customer's identity is not exposed to the operator.
class SupportRequest {
  const SupportRequest({required this.id, required this.category, required this.message, required this.createdAt, this.bookingId});
  final String id;

  /// Wire value: order | payment | app | other.
  final String category;
  final String message;
  final String? bookingId;
  final DateTime createdAt;
}

abstract class SupportApi {
  /// Open requests, oldest first (server order).
  Future<List<SupportRequest>> open();

  /// Answers one request. The server answers 409 when it was already answered.
  Future<void> reply(String id, String text);
}

/// Control part of the Home Services contract (`/api/v1/control/support-requests`).
class HttpSupportApi implements SupportApi {
  HttpSupportApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 100)});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  http.Request _req(String method, String path) => http.Request(method, Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json';

  @override
  Future<List<SupportRequest>> open() async {
    final body = await controlJson(send, timeout, () => _req('GET', '/api/v1/control/support-requests'));
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        SupportRequest(
          id: j['id'] as String,
          category: (j['category'] as String?) ?? 'other',
          message: j['message'] as String,
          bookingId: j['bookingId'] as String?,
          createdAt: HttpDisputesApi.wall(j['createdAt'] as String),
        ),
    ];
  }

  @override
  Future<void> reply(String id, String text) async {
    await controlJson(
      send,
      timeout,
      () => _req('POST', '/api/v1/control/support-requests/$id/reply')
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'reply': text.trim()}),
    );
  }
}
