import 'package:zangar_control/notifications/control_notifications_api.dart';

import '../orders_test.dart' show FakeOrders;

/// Orders client that also serves the operator's alert feed.
class FakeNoticeOrders extends FakeOrders implements ControlNotificationsApi {
  var read = false;
  Object? markError;

  @override
  Future<ControlNoticeFeed> notifications() async => (
    unread: read ? 0 : 1,
    items: [
      (
        id: 1,
        bookingId: 'o1',
        orderNumber: 'Z-100500',
        serviceTitle: 'Сантехник',
        action: 'dispute_opened',
        at: DateTime(2026, 12, 20, 10, 5),
        read: read,
      ),
    ],
  );

  @override
  Future<void> markAllRead() async {
    if (markError != null) throw markError!;
    read = true;
  }
}
