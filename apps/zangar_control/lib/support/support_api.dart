import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../disputes/models.dart';
import '../net/control_timeouts.dart';

/// One customer support request as returned to Control. The customer's identity is not exposed to the operator.
class SupportRequest {
  const SupportRequest({
    required this.id,
    required this.category,
    required this.message,
    required this.createdAt,
    this.bookingId,
    this.status = 'open',
    this.reply,
    this.repliedAt,
    this.orderNumber = '',
    this.serviceTitle = '',
    this.partnerName = '',
    this.specialistName,
    this.slot,
  });
  final String id;

  /// Wire value: order | payment | app | other.
  final String category;
  final String message;
  final String? bookingId;
  final DateTime createdAt;

  /// Wire value: open | answered.
  final String status;
  final String? reply;
  final DateTime? repliedAt;

  /// Linked order context; empty when the request has no booking.
  final String orderNumber;
  final String serviceTitle;
  final String partnerName;
  final String? specialistName;
  final DateTime? slot;
}

abstract class SupportApi {
  /// Every request (newest first), or one status when [status] is given (server order).
  Future<List<SupportRequest>> list({String? status});

  /// Answers one request. The server answers 409 when it was already answered.
  Future<void> reply(String id, String text);

  /// The request thread (consumer/control messages with their photos).
  Future<List<ThreadMessage>> messages(String id);

  /// Fresh short-lived read URL for a thread photo. A credential: never store or log it.
  Future<String> photoViewUrl(String id, String photoId);
}

/// Control part of the Home Services contract (`/api/v1/control/support-requests`).
class HttpSupportApi implements SupportApi {
  HttpSupportApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.coldStart,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  http.Request _req(String method, String path) =>
      http.Request(method, Uri.parse('$baseUrl$path'))
        ..headers['Accept'] = 'application/json';

  @override
  Future<List<SupportRequest>> list({String? status}) async {
    final query = status == null ? '' : '?status=$status';
    final body = await controlJson(
      send,
      timeout,
      () => _req('GET', '/api/v1/control/support-requests$query'),
    );
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        SupportRequest(
          id: j['id'] as String,
          category: (j['category'] as String?) ?? 'other',
          message: j['message'] as String,
          bookingId: j['bookingId'] as String?,
          createdAt: HttpDisputesApi.wall(j['createdAt'] as String),
          status: (j['status'] as String?) ?? 'open',
          reply: j['reply'] as String?,
          repliedAt: j['repliedAt'] == null
              ? null
              : HttpDisputesApi.wall(j['repliedAt'] as String),
          orderNumber: (j['orderNumber'] as String?) ?? '',
          serviceTitle: (j['serviceTitle'] as String?) ?? '',
          partnerName: (j['partnerName'] as String?) ?? '',
          specialistName: j['specialistName'] as String?,
          slot: j['slot'] == null
              ? null
              : HttpDisputesApi.wall(j['slot'] as String),
        ),
    ];
  }

  @override
  Future<List<ThreadMessage>> messages(String id) async {
    final body = await controlJson(
      send,
      timeout,
      () => _req('GET', '/api/v1/control/support-requests/$id/messages'),
    );
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        ThreadMessage(
          id: j['id'] as String,
          authorRole: (j['authorRole'] as String?) ?? 'consumer',
          body: (j['body'] as String?) ?? '',
          createdAt: HttpDisputesApi.wall(j['createdAt'] as String),
          photos: [
            for (final p
                in ((j['photos'] as List<dynamic>?) ?? const [])
                    .cast<Map<String, dynamic>>())
              ThreadPhoto(
                id: p['id'] as String,
                contentType:
                    (p['contentType'] as String?) ?? 'application/octet-stream',
                sizeBytes: ((p['sizeBytes'] as num?) ?? 0).toInt(),
              ),
          ],
        ),
    ];
  }

  @override
  Future<String> photoViewUrl(String id, String photoId) async {
    final body = await controlJson(
      send,
      timeout,
      () => _req(
        'GET',
        '/api/v1/control/support-requests/$id/photos/$photoId/view',
      ),
    );
    return (body as Map<String, dynamic>)['url'] as String;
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
