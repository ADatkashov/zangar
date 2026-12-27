import 'dart:convert';

import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import '../booking/booking_wall_time.dart';
import 'support_center.dart';

class HttpSupportApi implements SupportApi {
  const HttpSupportApi(this.transport);

  final BookingTransport transport;

  SupportRequest _support(Map<String, dynamic> j) => SupportRequest(
    id: j['id'] as String,
    category: SupportCategory.values.firstWhere(
      (c) => c.name == j['category'],
      orElse: () => SupportCategory.other,
    ),
    message: j['message'] as String,
    answered: j['status'] == 'answered',
    reply: j['reply'] as String?,
    createdAt: bookingWallTime(j['createdAt'] as String),
    repliedAt: j['repliedAt'] == null
        ? null
        : bookingWallTime(j['repliedAt'] as String),
  );

  @override
  Future<List<SupportRequest>> listSupportRequests() async {
    final list = await transport.json(
      () => transport.get(transport.uri('/api/v1/me/support-requests')),
    ) as List<dynamic>;
    return [for (final j in list.cast<Map<String, dynamic>>()) _support(j)];
  }

  @override
  Future<SupportRequest> createSupportRequest(
    String id,
    SupportCategory category,
    String message, {
    List<String> photoIds = const [],
  }) async {
    try {
      final j = await transport.json(
        () =>
            http.Request(
                'PUT',
                transport.uri('/api/v1/me/support-requests/$id'),
              )
              ..headers['Content-Type'] = 'application/json'
              ..headers['Accept'] = 'application/json'
              ..body = jsonEncode({
                'category': category.name,
                'message': message,
                if (photoIds.isNotEmpty) 'photoIds': photoIds,
              }),
      ) as Map<String, dynamic>;
      return _support(j);
    } on BookingApiException catch (e) {
      if (e.status == 422 && e.code == 'support_limit') {
        throw const SupportLimitReached();
      }
      rethrow;
    }
  }
}
