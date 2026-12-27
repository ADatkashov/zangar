import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import '../booking/http_backend.dart' show HttpBackend;
import '../checkout/checkout_api.dart' show PhotoUploader;
import 'account_api.dart';

/// Wire side of the account screens, on the backend's authorised transport (`HttpBackend` is at its size budget).
class HttpAccountApi implements AccountApi {
  const HttpAccountApi(this.transport);

  factory HttpAccountApi.of(HttpBackend backend) => HttpAccountApi(BookingTransport(backend.baseUrl, backend.send, backend.timeout));

  final BookingTransport transport;

  Future<Map<String, dynamic>> _get(String path) async => await transport.json(() => transport.get(transport.uri(path))) as Map<String, dynamic>;

  @override
  Future<ProfileDetails> profileDetails() async {
    final j = await _get('/api/v1/me/profile');
    return (phone: j['phone'] as String?, avatarUrl: j['avatarUrl'] as String?);
  }

  @override
  Future<List<MyReview>> myReviews() async => [
        for (final r in ((await _get('/api/v1/me/reviews'))['items'] as List).cast<Map<String, dynamic>>())
          MyReview(
            orderId: r['orderId'] as String,
            orderNumber: '${r['orderNumber']}',
            serviceTitle: r['serviceTitle'] as String,
            performerName: r['performerName'] as String?,
            rating: (r['rating'] as num).toInt(),
            comment: r['comment'] as String?,
            createdAt: DateTime.parse(r['createdAt'] as String),
            published: r['state'] == 'published',
            reply: r['reply'] as String?,
          ),
      ];

  static DeletionStatus _status(Map<String, dynamic> j) =>
      DeletionStatus(scheduledFor: j['status'] == 'pending' ? DateTime.parse(j['scheduledFor'] as String) : null);

  @override
  Future<DeletionStatus> deletionStatus() async => _status(await _get('/api/v1/me/account-deletion'));

  @override
  Future<DeletionStatus> requestDeletion() async {
    try {
      final j = await transport.json(() => http.Request('POST', transport.uri('/api/v1/me/account-deletion'))
        ..headers.addAll(BookingTransport.jsonHeaders)
        ..body = jsonEncode({'confirm': true})) as Map<String, dynamic>;
      return _status(j);
    } on BookingApiException catch (e) {
      if (e.code == 'active_orders') throw const ActiveOrdersException();
      rethrow;
    }
  }

  @override
  Future<void> cancelDeletion() async {
    await transport.json(() => http.Request('DELETE', transport.uri('/api/v1/me/account-deletion')), ok: const {200, 204});
  }

  http.Request _post(String path, [Object? body]) {
    final r = http.Request('POST', transport.uri(path))..headers.addAll(BookingTransport.jsonHeaders);
    if (body != null) r.body = jsonEncode(body);
    return r;
  }

  @override
  Future<void> uploadAvatar(Uint8List bytes, String contentType, PhotoUploader uploader) async {
    final ticket = await transport.json(() => _post('/api/v1/me/profile/avatar', {'contentType': contentType, 'sizeBytes': bytes.length})) as Map<String, dynamic>;
    await uploader.put(ticket['uploadUrl'] as String, bytes, contentType, (_) {});
    await transport.json(() => _post('/api/v1/me/profile/avatar/${ticket['id']}/confirm'));
  }

  @override
  Future<void> removeAvatar() async {
    await transport.json(() => http.Request('DELETE', transport.uri('/api/v1/me/profile/avatar')), ok: const {200, 204});
  }
}
