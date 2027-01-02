import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/access/partner_access.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/service_status_screen.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_business/ui/incoming_order_screen.dart';
import 'package:zangar_business/ui/schedule_screen.dart';
import 'package:zangar_business/ui/team_screen.dart';
import 'package:zangar_business/ui/service_details_screen.dart';
import 'package:zangar_business/ui/services_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart' show FakeApi;
import 'service_fixtures.dart';
import 'support/order_fixture.dart';

// Permission sets as served by GET /partner/access for each role (ADR 015).
const _manager = ['OFFERS_READ', 'OFFERS_WRITE', 'BOOKINGS_READ', 'BOOKINGS_READ_ALL', 'BOOKINGS_WRITE', 'BOOKINGS_WRITE_ASSIGNED', 'BOOKINGS_COMPLETE'];
const _staff = ['OFFERS_READ', 'BOOKINGS_READ', 'BOOKINGS_WRITE_ASSIGNED'];
const _viewer = ['OFFERS_READ', 'BOOKINGS_READ', 'BOOKINGS_READ_ALL'];

Future<void> _pump(WidgetTester t, PartnerPermissions p, Widget home, {double height = 2400}) async {
  t.view.physicalSize = Size(800, height);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (_, child) => PartnerAccessScope(permissions: p, child: child!),
    home: home,
  ));
  await t.pumpAndSettle();
}

void main() {
  group('PartnerPermissions', () {
    test('maps the role matrix to UI capabilities', () {
      final m = PartnerPermissions('MANAGER', _manager.toSet());
      expect([m.canWriteOffers, m.canDecideOrders, m.canWriteJob, m.canComplete], everyElement(isTrue));
      final s = PartnerPermissions('STAFF', _staff.toSet());
      expect([s.canWriteOffers, s.canDecideOrders, s.canComplete], everyElement(isFalse));
      expect(s.canWriteJob, isTrue);
      final v = PartnerPermissions('VIEWER', _viewer.toSet());
      expect([v.canWriteOffers, v.canDecideOrders, v.canWriteJob, v.canComplete], everyElement(isFalse));
      expect(v.canReadAllBookings, isTrue);
      expect(PartnerPermissions.open.canWriteOffers, isTrue); // unknown: the server decides
    });

    test('HttpPartnerAccessApi parses the server answer and fails open to null', () async {
      http.Response ok(String b, [int code = 200]) => http.Response(b, code);
      final api = HttpPartnerAccessApi(baseUrl: 'http://x', send: (_) async => ok(jsonEncode({'role': 'VIEWER', 'permissions': _viewer})));
      final p = (await api.load())!;
      expect(p.role, 'VIEWER');
      expect(p.canWriteOffers, isFalse);
      expect(await HttpPartnerAccessApi(baseUrl: 'http://x', send: (_) async => ok('{}', 403)).load(), isNull);
      expect(await HttpPartnerAccessApi(baseUrl: 'http://x', send: (_) async => throw Exception('down')).load(), isNull);
    });
  });

  group('services', () {
    testWidgets('VIEWER and STAFF get a read-only list: no add button, no status or edit actions', (t) async {
      for (final role in [_viewer, _staff]) {
        await _pump(t, PartnerPermissions('X', role.toSet()), ServicesScreen(key: UniqueKey(), api: FakeServices([offer()])));
        expect(find.text('Электрик'), findsOneWidget);
        expect(find.byKey(const Key('add-service')), findsNothing);
        await t.tap(find.byKey(const Key('service-o1')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('svc-details-edit')), findsNothing);
        expect(find.byKey(const Key('svc-details-menu-status')), findsNothing);
        await t.pumpWidget(const SizedBox()); // drops the pushed details before the next role
      }
    });

    testWidgets('MANAGER keeps add and the offer actions', (t) async {
      await _pump(t, PartnerPermissions('MANAGER', _manager.toSet()), ServicesScreen(key: UniqueKey(), api: FakeServices([offer()])));
      expect(find.byKey(const Key('add-service')), findsOneWidget);
      await t.tap(find.byKey(const Key('service-o1')));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.byKey(const Key('svc-details-edit')), 200, scrollable: find.byType(Scrollable).last);
      expect(find.byKey(const Key('svc-details-edit')), findsOneWidget);
      expect(find.byKey(const Key('svc-details-menu-status')), findsOneWidget);
    });

    testWidgets('status screen: VIEWER gets a read-only switch and no actions; MANAGER keeps them', (t) async {
      await _pump(t, PartnerPermissions('VIEWER', _viewer.toSet()), ServiceStatusScreen(key: UniqueKey(), api: FakeServices([offer()]), offer: offer()));
      expect(find.byKey(const Key('svc-status-toggle')), findsNothing);
      expect(find.byKey(const Key('svc-status-archive')), findsNothing);
      await _pump(t, PartnerPermissions('MANAGER', _manager.toSet()), ServiceStatusScreen(key: UniqueKey(), api: FakeServices([offer()]), offer: offer()));
      expect(find.byKey(const Key('svc-status-toggle')), findsOneWidget);
    });

    testWidgets('details: VIEWER sees no edit, toggle or restore; MANAGER does', (t) async {
      await _pump(t, PartnerPermissions('VIEWER', _viewer.toSet()), ServiceDetailsScreen(key: UniqueKey(), api: FakeServices([offer()]), offer: offer()));
      expect(find.byKey(const Key('svc-details-edit')), findsNothing);
      expect(find.byKey(const Key('svc-details-toggle')), findsNothing);
      await _pump(t, PartnerPermissions('VIEWER', _viewer.toSet()), ServiceDetailsScreen(key: UniqueKey(), api: FakeServices([offer(archived: true, active: false)]), offer: offer(archived: true, active: false)));
      expect(find.byKey(const Key('svc-details-restore')), findsNothing);
      await _pump(t, PartnerPermissions('MANAGER', _manager.toSet()), ServiceDetailsScreen(key: UniqueKey(), api: FakeServices([offer()]), offer: offer()));
      expect(find.byKey(const Key('svc-details-edit')), findsOneWidget);
      expect(find.byKey(const Key('svc-details-toggle')), findsOneWidget);
    });
  });

  group('orders', () {
    Order pending() => namedOrder(OrderStatus.pending, 'p1', 'Сантехник', number: 'HS-1');
    Order confirmed() => namedOrder(OrderStatus.confirmed, 'c1', 'Сантехник', number: 'HS-2');

    testWidgets('VIEWER and STAFF cannot confirm, decline, assign or reschedule', (t) async {
      for (final role in [_viewer, _staff]) {
        await _pump(t, PartnerPermissions('X', role.toSet()), OrderScreen(key: UniqueKey(), order: pending(), api: FakeApi([pending()])));
        expect(find.byKey(const Key('action-confirm')), findsNothing);
        expect(find.byKey(const Key('action-decline')), findsNothing);
        await _pump(t, PartnerPermissions('X', role.toSet()), OrderScreen(key: UniqueKey(), order: confirmed(), api: FakeApi([confirmed()])));
        expect(find.byKey(const Key('action-assign')), findsNothing);
        expect(find.byKey(const Key('action-reschedule')), findsNothing);
        expect(find.byKey(const Key('action-cancel')), findsNothing);
      }
    });

    testWidgets('MANAGER keeps the order actions', (t) async {
      final p = PartnerPermissions('MANAGER', _manager.toSet());
      await _pump(t, p, OrderScreen(key: UniqueKey(), order: pending(), api: FakeApi([pending()])));
      expect(find.byKey(const Key('action-confirm')), findsOneWidget);
      expect(find.byKey(const Key('action-decline')), findsOneWidget);
      await _pump(t, p, OrderScreen(key: UniqueKey(), order: confirmed(), api: FakeApi([confirmed()])));
      expect(find.byKey(const Key('action-assign')), findsOneWidget);
    });

    testWidgets('without a scope everything stays visible (server is the authority)', (t) async {
      await _pump(t, PartnerPermissions.open, OrderScreen(key: UniqueKey(), order: pending(), api: FakeApi([pending()])));
      expect(find.byKey(const Key('action-confirm')), findsOneWidget);
    });
  });

  group('queue, team and schedule', () {
    Order pending() => namedOrder(OrderStatus.pending, 'p1', 'Сантехник', number: 'HS-1');
    final staff = PartnerPermissions('STAFF', _staff.toSet());
    final manager = PartnerPermissions('MANAGER', {..._manager, 'SCHEDULE_WRITE'});

    testWidgets('incoming order offers no decision to STAFF', (t) async {
      for (final (p, matcher) in [(staff, findsNothing), (manager, findsOneWidget)]) {
        await _pump(t, p, IncomingOrderScreen(key: UniqueKey(), order: pending(), api: FakeApi([pending()])));
        expect(find.byKey(const Key('incoming-accept')), matcher);
        await _pump(t, PartnerPermissions('VIEWER', _viewer.toSet()), IncomingOrderScreen(key: UniqueKey(), order: pending(), api: FakeApi([pending()])));
        expect(find.byKey(const Key('incoming-call')), findsNothing);
      }
    });

    testWidgets('team add and schedule save need SCHEDULE_WRITE', (t) async {
      for (final (p, matcher) in [(staff, findsNothing), (manager, findsOneWidget)]) {
        await _pump(t, p, Scaffold(body: TeamScreen(key: UniqueKey(), api: FakeApi([pending()]))));
        expect(find.byKey(const Key('add-specialist')), matcher);
        await _pump(t, p, ScheduleScreen(key: UniqueKey(), api: FakeApi([pending()])), height: 4800);
        expect(find.byKey(const Key('schedule-save')), matcher);
      }
    });
  });
}
