import 'dart:convert';

import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import '../checkout/checkout_api.dart' show PhotoTicket;
import 'threads_api.dart';

class HttpThreadsApi implements ThreadsApi {
  const HttpThreadsApi(this.transport);

  final BookingTransport transport;

  String _threadBase(ThreadRef ref) => switch (ref) {
    DisputeThreadRef(:final bookingId, :final disputeId) =>
      '/api/v1/booking-requests/$bookingId/disputes/$disputeId',
    SupportThreadRef(:final supportId) =>
      '/api/v1/me/support-requests/$supportId',
  };

  @override
  Future<List<ThreadMessage>> threadMessages(ThreadRef ref) async {
    final list = await transport.json(
      () => transport.get(transport.uri('${_threadBase(ref)}/messages')),
    ) as List<dynamic>;
    return [
      for (final j in list) ThreadMessage.fromJson(j as Map<String, dynamic>),
    ];
  }

  @override
  Future<ThreadMessage> postThreadMessage(
    ThreadRef ref, {
    required String id,
    required String body,
    List<String> photoIds = const [],
  }) async {
    final j = await transport.json(
      () => http.Request('POST', transport.uri('${_threadBase(ref)}/messages'))
        ..headers.addAll(BookingTransport.jsonHeaders)
        ..body = jsonEncode({
          'id': id,
          'body': body,
          if (photoIds.isNotEmpty) 'photoIds': photoIds,
        }),
    ) as Map<String, dynamic>;
    return ThreadMessage.fromJson(j);
  }

  @override
  Future<String> cancelDispute(String bookingId, String disputeId) async {
    final j = await transport.json(
      () => http.Request(
        'POST',
        transport.uri(
          '/api/v1/booking-requests/$bookingId/disputes/$disputeId/cancel',
        ),
      )..headers['Accept'] = 'application/json',
    ) as Map<String, dynamic>;
    return (j['status'] as String?) ?? 'cancelled';
  }

  @override
  Future<PhotoTicket> reserveThreadPhoto(
    ThreadRef ref,
    String contentType,
    int sizeBytes,
  ) async {
    final j = await transport.json(
      () => http.Request('POST', transport.uri('${_threadBase(ref)}/photos'))
        ..headers.addAll(BookingTransport.jsonHeaders)
        ..body = jsonEncode({
          'contentType': contentType,
          'sizeBytes': sizeBytes,
        }),
    ) as Map<String, dynamic>;
    return PhotoTicket(
      id: (j['photo'] as Map<String, dynamic>)['id'] as String,
      uploadUrl: j['uploadUrl'] as String,
    );
  }

  @override
  Future<void> confirmThreadPhoto(ThreadRef ref, String photoId) async {
    await transport.json(
      () => http.Request(
        'POST',
        transport.uri('${_threadBase(ref)}/photos/$photoId/confirm'),
      )..headers['Accept'] = 'application/json',
    );
  }

  @override
  Future<String> threadPhotoUrl(ThreadRef ref, String photoId) async {
    final j = await transport.json(
      () => transport.get(
        transport.uri('${_threadBase(ref)}/photos/$photoId/view'),
      ),
    ) as Map<String, dynamic>;
    return j['url'] as String;
  }
}
