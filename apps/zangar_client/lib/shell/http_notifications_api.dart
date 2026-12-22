import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import '../booking/booking_wall_time.dart';
import 'notification_center.dart';

class HttpNotificationsApi implements NotificationsApi {
  const HttpNotificationsApi(this.transport);

  final BookingTransport transport;

  @override
  Future<NotificationFeed> notifications() async {
    final j = await transport.json(
      () => transport.get(transport.uri('/api/v1/me/notifications')),
    ) as Map<String, dynamic>;
    return NotificationFeed(
      unread: (j['unread'] as num).toInt(),
      items: [
        for (final i
            in (j['items'] as List<dynamic>).cast<Map<String, dynamic>>())
          AppNotification(
            id: (i['id'] as num).toInt(),
            bookingId: i['bookingId'] as String,
            serviceTitle: i['serviceTitle'] as String,
            status: AppNotification.parseStatus(i['status'] as String),
            at: bookingWallTime(i['at'] as String),
            read: i['read'] as bool,
            action: i['action'] as String?,
            orderNumber: i['orderNumber'] as String?,
            street: i['street'] as String?,
            apartment: i['apartment'] as String?,
            detail: i['detail'] as String?,
          ),
      ],
    );
  }

  @override
  Future<void> markNotificationsRead() async {
    await transport.json(
      () =>
          http.Request('POST', transport.uri('/api/v1/me/notifications/read'))
            ..headers['Accept'] = 'application/json',
      ok: const {200, 204},
    );
  }
}
