import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/beauty/beauty_domain.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_section.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'support/beauty_fake.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

Future<BeautyDomain> beautyShell(WidgetTester t, FakeBeauty fake, {Size size = const Size(1440, 900)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final domain = BeautyDomain(fake.api, cities: (_) async => const [('almaty', 'Almaty')]);
  await domain.load();
  final settings = AppSettings();
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: ControlShell(
      api: FakeApi([dispute()]),
      partners: FakePartners(),
      support: FakeSupport(),
      settings: settings,
      onSignOut: () {},
      domains: [domain],
    ),
  ));
  await t.pumpAndSettle();
  return domain;
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

/// The desktop top bar keeps the directions in a menu; the phone shows them as chips in the drawer.
Future<void> openDirection(WidgetTester t, String id) async {
  if (find.byKey(Key('domain-$id')).evaluate().isEmpty) {
    // Desktop keeps them in the top bar menu, a phone in the drawer behind «Ещё».
    final menu = find.byKey(const Key('domain-switch')).evaluate().isEmpty ? 'tab-more' : 'domain-switch';
    await tapKey(t, menu);
  }
  await tapKey(t, 'domain-$id');
}

Future<void> openBeauty(WidgetTester t, [String? section]) async {
  await openDirection(t, 'beauty');
  if (section != null) await tapKey(t, section);
}

void main() {
  test('sections follow the Beauty permissions of the operator', () async {
    Future<List<ControlSection>> sections(List<String> permissions) async {
      final domain = BeautyDomain(FakeBeauty(permissions: permissions).api);
      await domain.load();
      return [for (final s in ControlSection.values) if (domain.covers(s)) s];
    }

    expect(await sections(['ORDERS_READ']),
        containsAll([ControlSection.business, ControlSection.orders, ControlSection.reviews, ControlSection.catalog]));
    expect(await sections(['ORDERS_READ']), isNot(contains(ControlSection.admins)));
    expect(await sections(['ORDERS_READ']), isNot(contains(ControlSection.overview)));
    expect(await sections(['AUDIT_READ']), contains(ControlSection.admins));
    expect(await sections(const []), isEmpty);
  });

  test('a console without a Beauty role or service has no Beauty direction, an outage keeps it', () async {
    for (final (status, available) in [(403, true), (404, false), (502, true)]) {
      final domain = BeautyDomain(FakeBeauty(meStatus: status).api);
      await domain.load();
      expect(domain.available, available, reason: '$status');
    }
    final none = BeautyDomain(FakeBeauty(permissions: const []).api);
    await none.load();
    expect(none.available, isFalse);
  });

  test('sign-out forgets the operator', () async {
    final domain = BeautyDomain(FakeBeauty().api);
    await domain.load();
    domain.reset();
    expect(domain.me, isNull);
    expect(domain.available, isFalse);
  });

  testWidgets('the switch moves between Home Services and Beauty, and is absent without the direction', (t) async {
    final fake = FakeBeauty(meStatus: 404);
    await beautyShell(t, fake);
    expect(find.byKey(const Key('domain-switch')), findsNothing);
    await t.pumpWidget(const SizedBox());

    await beautyShell(t, FakeBeauty());
    expect(find.byKey(const Key('beauty-overview')), findsNothing);
    await openBeauty(t);
    expect(find.byKey(const Key('beauty-banner')), findsOneWidget);
    expect(find.byKey(const Key('beauty-kpi-revenue')), findsOneWidget);
    await openDirection(t, 'home');
    expect(find.byKey(const Key('beauty-banner')), findsNothing);
  });

  testWidgets('suspending a salon needs a reason and sends it', (t) async {
    final fake = FakeBeauty();
    await beautyShell(t, fake);
    await openBeauty(t, 'tab-business');
    await tapKey(t, 'beauty-salon-s1');
    await tapKey(t, 'beauty-salon-open');
    await tapKey(t, 'beauty-suspend-s1');
    await t.tap(find.byKey(const Key('beauty-reason-ok')));
    await t.pumpAndSettle();
    expect(fake.writes, isEmpty);
    await t.enterText(find.byKey(const Key('beauty-reason')), 'Test reason');
    await t.pumpAndSettle();
    await tapKey(t, 'beauty-reason-ok');
    expect(fake.writes, ['POST /api/v1/control/partners/s1/suspend']);
    expect(fake.calls.where((c) => c.$1 == 'POST').single.$3, {'reason': 'Test reason'});
    expect(find.byKey(const Key('beauty-restore-s1')), findsOneWidget);
  });

  testWidgets('a read-only operator sees no moderation, publication, registration or operator controls', (t) async {
    final fake = FakeBeauty(permissions: const ['ORDERS_READ']);
    await beautyShell(t, fake);
    await openBeauty(t);
    expect(find.byKey(const Key('tab-admins')), findsNothing);
    await tapKey(t, 'tab-business');
    expect(find.byKey(const Key('beauty-salon-new')), findsNothing);
    await tapKey(t, 'beauty-salon-s1');
    expect(find.byKey(const Key('beauty-suspend-s1')), findsNothing);
    await tapKey(t, 'beauty-salon-open');
    expect(find.byKey(const Key('beauty-suspend-s1')), findsNothing);
    expect(find.byKey(const Key('beauty-tab-history')), findsNothing);
    await tapKey(t, 'shell-back');
    await tapKey(t, 'tab-reviews');
    expect(find.byKey(const Key('beauty-review-r1')), findsOneWidget);
    expect(find.byKey(const Key('beauty-publish-r1')), findsNothing);
    expect(fake.writes, isEmpty);
  });

  testWidgets('the appointment registry filters by status on the server and opens a visit', (t) async {
    final fake = FakeBeauty();
    await beautyShell(t, fake);
    await openBeauty(t, 'tab-orders');
    await tapKey(t, 'beauty-status');
    await t.tap(find.byType(PopupMenuItem<String>).at(1)); // after «Все»: pending
    await t.pumpAndSettle();
    expect(fake.calls.last.$2.queryParameters['status'], 'pending');
    await tapKey(t, 'beauty-appointment-a1');
    expect(find.byKey(const Key('beauty-history-0')), findsOneWidget);
  });

  testWidgets('a review is published through the API', (t) async {
    final fake = FakeBeauty();
    await beautyShell(t, fake);
    await openBeauty(t, 'tab-reviews');
    expect(fake.calls.last.$2.queryParameters['published'], 'false');
    await tapKey(t, 'beauty-publish-r1');
    expect(fake.writes, ['PUT /api/v1/control/reviews/r1/publication']);
    expect(fake.reviewPublished, isTrue);
  });

  testWidgets('operators cannot change themselves, and a refusal is explained', (t) async {
    final fake = FakeBeauty()..refuse = (409, 'last_super_admin');
    await beautyShell(t, fake);
    await openBeauty(t, 'tab-admins');
    expect(find.byKey(const Key('beauty-active-me-1')), findsNothing);
    expect(find.byKey(const Key('beauty-role-me-1')), findsNothing);
    await tapKey(t, 'beauty-active-op-2');
    await tapKey(t, 'beauty-reason-ok');
    expect(fake.writes, ['POST /api/v1/control/admins/op-2/deactivate']);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('empty lists and failed loads say so and can be retried', (t) async {
    final fake = FakeBeauty(rows: false);
    await beautyShell(t, fake);
    await openBeauty(t, 'tab-business');
    expect(find.byKey(const Key('beauty-empty')), findsOneWidget);
    await t.pumpWidget(const SizedBox());

    final down = FakeBeauty(meStatus: 502);
    await beautyShell(t, down);
    await openBeauty(t);
    expect(find.byKey(const Key('beauty-load-error')), findsOneWidget);
    down.meStatus = 200;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('beauty-banner')), findsOneWidget);
  });

  for (final size in const [Size(390, 844), Size(1440, 900)]) {
    testWidgets('every Beauty section lays out at ${size.width}', (t) async {
      await beautyShell(t, FakeBeauty(), size: size);
      await openBeauty(t);
      for (final section in ['tab-orders', 'tab-reviews', 'tab-business', 'tab-catalog', 'tab-admins']) {
        if (find.byKey(Key(section)).evaluate().isEmpty) await tapKey(t, 'tab-more');
        await tapKey(t, section);
        expect(t.takeException(), isNull, reason: section);
      }
    });
  }

  testWidgets('analytics reads the period and city from the platform figures', (t) async {
    final fake = FakeBeauty();
    await beautyShell(t, fake);
    await openBeauty(t, 'tab-analytics');
    expect(find.byKey(const Key('beauty-day-bars')), findsOneWidget);
    expect(find.byKey(const Key('beauty-top-s1')), findsOneWidget);
    await tapKey(t, 'beauty-analytics-period');
    await t.tap(find.byType(PopupMenuItem<String>).at(1)); // 7 days
    await t.pumpAndSettle();
    final last = fake.calls.lastWhere((c) => c.$2.path.endsWith('/control/analytics')).$2;
    expect(DateTime.parse(last.queryParameters['to']!).difference(DateTime.parse(last.queryParameters['from']!)).inDays, 6);
    expect(last.queryParameters.containsKey('city'), isFalse);
  });
}
