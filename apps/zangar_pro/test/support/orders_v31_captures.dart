import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/ui/notifications_screen.dart';

import 'fake_jobs.dart';
import 'shot.dart';

/// V3.1 captures of the Orders tab, its filter and the notifications at the Figma frame size (390x844).
const _frame = Size(390, 844);

DateTime _at(int days, int hour) {
  final now = CityTime.now();
  return DateTime(now.year, now.month, now.day + days, hour);
}

Job _job(String id, JobStatus status, String title, DateTime slot, String number, String street, String flat) => Job(
  id: id,
  status: status,
  serviceTitle: title,
  slot: slot,
  street: street,
  apartment: flat,
  version: 1,
  orderNumber: number,
  customerName: 'Алия Н.',
);

List<Job> _jobs() => [
  _job('a', JobStatus.accepted, 'Замена смесителя', _at(0, 14), 'Z-100042', 'ул. Абая, 24', 'кв. 18'),
  _job('b', JobStatus.accepted, 'Установка розетки', _at(0, 17), 'Z-100047', 'мкр Самал-2', '33'),
  _job('c', JobStatus.completed, 'Чистка кондиционера', _at(-2, 12), 'Z-100051', 'ул. Абая, 24', 'кв. 18'),
  _job('d', JobStatus.completed, 'Ремонт розетки', _at(-4, 11), 'Z-100031', 'ул. Абая, 24', 'кв. 18'),
  _job('e', JobStatus.completed, 'Сборка шкафа', _at(-5, 10), 'Z-100027', 'ул. Абая, 24', 'кв. 18'),
];

Feed _feed() {
  final now = CityTime.now();
  FeedItem item(int id, String action, Duration ago, {String title = 'Замена смесителя'}) => FeedItem(
    id: id,
    bookingId: 'a',
    serviceTitle: title,
    action: action,
    status: 'accepted',
    at: now.subtract(ago),
    read: false,
    orderNumber: 'Z-100042',
  );
  return Feed(
    unread: 4,
    items: [
      item(1, 'assign', Duration.zero),
      item(2, 'reschedule', const Duration(hours: 2)),
      item(3, 'payment_claimed', const Duration(hours: 3)),
      item(4, 'estimate_approved', const Duration(hours: 4)),
    ],
  );
}

void registerOrdersV31Captures() {
  testWidgets('capture v31 orders tab', skip: !shotsEnabled, (t) async {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final seg in ['all', 'fresh', 'active', 'history', 'filter']) {
        final api = FakeApi(_jobs())..feedData = const Feed(unread: 1, items: []);
        await captureScreen(
          t,
          'v31-orders-$seg${mode == ThemeMode.dark ? '-dark' : ''}',
          ProShell(key: UniqueKey(), api: api, settings: AppSettings(), onSignOut: () {}),
          logical: _frame,
          mode: mode,
          statusInset: 44,
          settle: (t) async {
            await t.pumpAndSettle();
            await t.tap(find.byKey(const Key('tab-orders')));
            await t.pumpAndSettle();
            if (seg == 'filter') {
              await t.tap(find.byTooltip('Фильтр'));
            } else if (seg != 'all') {
              if (seg == 'history') await t.ensureVisible(find.byKey(Key('seg-$seg')));
              await t.pumpAndSettle();
              await t.tap(find.byKey(Key('seg-$seg')));
            }
            await t.pumpAndSettle();
          },
        );
      }
    }
  });

  testWidgets('capture v31 notifications', skip: !shotsEnabled, (t) async {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final (name, feed) in [('list', _feed()), ('empty', const Feed(unread: 0, items: []))]) {
        await captureScreen(
          t,
          'v31-notifications-$name${mode == ThemeMode.dark ? '-dark' : ''}',
          ProNotificationsScreen(key: UniqueKey(), load: () async => feed, markRead: () async {}),
          logical: _frame,
          mode: mode,
          statusInset: 44,
        );
      }
    }
  });
}
