import 'package:zangar_client/account/account_widgets.dart' show AccountHeader;
import 'package:zangar_design/zangar_design.dart' show ZV31IconButton;
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:zangar_client/booking/http_backend.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/shell/notification_center.dart';

import 'booking_test.dart' show FakeBackend, electrician, pause, signedIn;

class FakeNotifications implements NotificationsApi {
  FakeNotifications(this.items);
  List<AppNotification> items;
  bool offline = false;
  int markCalls = 0;

  @override
  Future<NotificationFeed> notifications() async {
    if (offline) throw Exception('offline');
    return NotificationFeed(unread: items.where((n) => !n.read).length, items: items);
  }

  @override
  Future<void> markNotificationsRead() async {
    if (offline) throw Exception('offline');
    markCalls++;
    items = [for (final n in items) AppNotification(id: n.id, bookingId: n.bookingId, serviceTitle: n.serviceTitle, status: n.status, at: n.at, read: true, action: n.action, orderNumber: n.orderNumber, street: n.street, apartment: n.apartment, detail: n.detail)];
  }
}

AppNotification note(int id, {bool read = false, BookingStatus? status = BookingStatus.confirmed}) =>
    AppNotification(id: id, bookingId: 'b$id', serviceTitle: 'Электрик', status: status, at: DateTime(2026, 12, 7, 10), read: read);

void main() {
  test('unread comes from the server; the badge clears only after the server accepted the read marker', () async {
    final api = FakeNotifications([note(2), note(1, read: true)]);
    final c = NotificationCenter(remote: api);
    await c.load();
    expect(c.unread, 1);
    api.offline = true;
    await c.markAllRead();
    expect(c.unread, 1); // server unreachable: nothing pretends to be read
    api.offline = false;
    await c.markAllRead();
    expect(c.unread, 0);
    expect(c.items.every((n) => n.read), isTrue);
    await c.markAllRead();
    expect(api.markCalls, 1); // nothing unread: no request
    api.offline = true;
    await c.load();
    expect(c.loadFailed, isTrue);
    c.clear();
    expect(c.items, isEmpty);
  });

  test('HttpBackend speaks the documented wire format and tolerates an unknown status', () async {
    final seen = <String>[];
    Future<http.Response> send(http.BaseRequest Function() build) async {
      final r = build();
      seen.add('${r.method} ${r.url.path}');
      if (r.method == 'POST') return http.Response('', 204);
      return http.Response(
        jsonEncode({
          'unread': 1,
          'items': [
            {'id': 7, 'bookingId': 'b7', 'serviceTitle': 'Электрик', 'action': 'reschedule', 'status': 'confirmed', 'at': '2026-12-07T10:00:00+05:00', 'read': false, 'orderNumber': 'Z-784392', 'detail': '2026-12-11T14:00:00+05:00'},
            {'id': 6, 'bookingId': 'b6', 'serviceTitle': 'Электрик', 'action': 'x', 'status': 'from_the_future', 'at': '2026-12-07T09:00:00+05:00', 'read': true},
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }

    final api = HttpBackend(baseUrl: 'https://x.test', send: send);
    final feed = await api.notifications();
    expect(feed.unread, 1);
    expect(feed.items.first.status, BookingStatus.confirmed);
    expect(feed.items.first.action, 'reschedule');
    expect(feed.items.first.orderNumber, 'Z-784392');
    expect(feed.items.first.detail, '2026-12-11T14:00:00+05:00');
    expect(feed.items.last.status, isNull);
    await api.markNotificationsRead();
    expect(seen, ['GET /api/v1/me/notifications', 'POST /api/v1/me/notifications/read']);
  });

  testWidgets('home bell shows the unread count, the screen lists the server items and clears the badge', (t) async {
    final api = FakeNotifications([note(2), note(1, status: null, read: true)]);
    final center = NotificationCenter(remote: api);
    final backend = FakeBackend(services: [electrician])..unread = 1;
    await signedIn(t, backend, openServices: false, notifications: center);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unread-dot')), findsOneWidget);
    await t.tap(find.byKey(const Key('open-notifications')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notification-2')), findsOneWidget);
    expect(find.byKey(const Key('notification-1')), findsOneWidget);
    expect(find.text('Статус заказа изменён'), findsOneWidget); // unknown status: generic text
    expect(api.markCalls, 0);
    expect(center.unread, 1); // opening the list reads nothing (127:104337 has "read all")
    await t.tap(find.byKey(const Key('notifications-read-all')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notifications-read-all')), findsNothing);
    expect(api.markCalls, 1);
    expect(center.unread, 0);
    backend.unread = 0; // the server's count after the read marker moved
    await t.tap(find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)));
    await pause(t);
    expect(find.byKey(const Key('unread-dot')), findsNothing);
  });

  testWidgets('an empty feed and a failed load are shown honestly', (t) async {
    final api = FakeNotifications([])..offline = true;
    final center = NotificationCenter(remote: api);
    await signedIn(t, FakeBackend(services: [electrician]), openServices: false, notifications: center);
    await t.tap(find.byKey(const Key('open-notifications')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notifications-failed')), findsOneWidget);
    api.offline = false;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notifications-empty')), findsOneWidget);
  });
}
