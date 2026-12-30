import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/access/partner_access.dart';
import 'package:zangar_business/marketing/marketing_api.dart';
import 'package:zangar_business/ui/home_shell.dart';
import 'package:zangar_business/ui/marketing_screen.dart';
import 'package:zangar_business/ui/price_format.dart';
import 'package:zangar_design/zangar_design.dart';

import 'marketing_fixtures.dart';
import 'order_fixtures.dart' show FakeApi;
import 'service_fixtures.dart' show FakeServices;

PartnerPermissions _role(String role, List<String> names) => PartnerPermissions(role, names.toSet());
final _owner = _role('OWNER', ['BOOKINGS_READ_ALL', 'FINANCE_READ', 'OFFERS_WRITE']);
final _viewer = _role('VIEWER', ['BOOKINGS_READ_ALL']);
final _staff = _role('STAFF', ['BOOKINGS_READ']);

class _MarketingOrders extends FakeApi implements MarketingProvider {
  _MarketingOrders(this.marketing) : super([]);
  @override
  final MarketingApi marketing;
}

Future<void> _pump(WidgetTester t, Widget home, {PartnerPermissions? p, String lang = 'ru', ThemeData? theme, double text = 1, Size size = const Size(400, 900)}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    key: UniqueKey(),
    theme: theme ?? zangarLightTheme(),
    locale: Locale(lang),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
      child: PartnerAccessScope(permissions: p ?? _owner, child: child!),
    ),
    home: home,
  ));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Finder _key(String k) => find.byKey(Key(k));

void main() {
  testWidgets('figures show only server values; withheld counts stay a dash', (t) async {
    final server = MarketingServer();
    await _pump(t, MarketingScreen(api: server.api), size: const Size(400, 1600));
    expect(find.text('42'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(2));
    expect(find.text('33 %'), findsOneWidget);
    expect(find.text(formatPrice(480000)), findsOneWidget);
    expect(server.requests.single.url.queryParameters.keys, ['from']);

    await _tap(t, _key('pill-0'));
    final from = DateTime.parse(server.requests.last.url.queryParameters['from']!);
    expect(DateTime.now().toUtc().difference(from).inDays, 7);
  });

  testWidgets('VIEWER sees figures without money and no promo codes', (t) async {
    final server = MarketingServer(finance: false);
    await _pump(t, MarketingScreen(api: server.api), p: _viewer, size: const Size(400, 1600));
    expect(_key('mkt-figures'), findsOneWidget);
    expect(_key('mkt-tab-promos'), findsNothing);
    expect(find.text('Деньги'), findsNothing);
    expect(server.requests.map((r) => r.url.path), everyElement(endsWith('/stats')));
  });

  testWidgets('codes: list, redemptions and deactivation', (t) async {
    final server = MarketingServer();
    await _pump(t, MarketingScreen(api: server.api), size: const Size(400, 1600));
    await _tap(t, _key('mkt-tab-promos'));
    expect(find.textContaining('клиент платит полную цену'), findsOneWidget);
    await _tap(t, _key('mkt-code-c1'));
    expect(find.textContaining('Зарезервирована'), findsOneWidget);
    await _tap(t, _key('mkt-deactivate'));
    await _tap(t, _key('mkt-deactivate-yes'));
    expect(server.writes.single.url.path, endsWith('/promos/c1/deactivate'));
    expect(find.text('Отключён'), findsOneWidget);
    expect(_key('mkt-deactivate'), findsNothing);
  });

  testWidgets('a member without OFFERS_WRITE can only read codes', (t) async {
    final server = MarketingServer();
    await _pump(t, MarketingScreen(api: server.api), p: _role('X', ['FINANCE_READ']));
    expect(_key('mkt-new'), findsNothing);
    await _tap(t, _key('mkt-code-c1'));
    expect(_key('mkt-deactivate'), findsNothing);
  });

  testWidgets('create: validates, sends only company-settable fields, keeps the form on a taken code', (t) async {
    final server = MarketingServer(codes: []);
    await _pump(t, MarketingScreen(api: server.api), size: const Size(400, 1800));
    await _tap(t, _key('mkt-tab-promos'));
    expect(_key('mkt-empty'), findsOneWidget);
    await _tap(t, _key('mkt-new'));
    await _tap(t, _key('mkt-create'));
    expect(server.writes, isEmpty);

    await t.enterText(_key('mkt-code-field'), 'spring-5');
    await t.enterText(_key('mkt-value'), '101');
    await _tap(t, _key('mkt-create'));
    expect(server.writes, isEmpty);

    await t.enterText(_key('mkt-value'), '5');
    server.failNext = 'promo_code_exists';
    await _tap(t, _key('mkt-create'));
    expect(find.text('Такой код уже занят'), findsOneWidget);

    await _tap(t, _key('mkt-create'));
    final body = jsonDecode(server.writes.last.body) as Map<String, dynamic>;
    expect(body.keys, unorderedEquals(['code', 'kind', 'value', 'audienceRule', 'startsAt', 'endsAt']));
    expect(body['code'], 'SPRING-5');
    expect(body['endsAt'], endsWith('T23:59:00+05:00'));
    expect(find.text('SPRING-5  −5 %'), findsOneWidget);
  });

  testWidgets('disabled feature, refused role and offline are told apart; retry recovers', (t) async {
    final server = MarketingServer(enabled: false);
    await _pump(t, MarketingScreen(api: server.api));
    await _tap(t, _key('mkt-tab-promos'));
    expect(_key('mkt-off'), findsOneWidget);
    expect(_key('mkt-new'), findsNothing);

    server.failStatus = 403;
    await _pump(t, MarketingScreen(api: server.api));
    expect(find.text('Ваша роль не позволяет это действие.'), findsOneWidget);

    server.failStatus = null;
    server.offline = true;
    await _pump(t, MarketingScreen(api: server.api));
    expect(_key('mkt-offline'), findsOneWidget);
    server.offline = false;
    await _tap(t, find.byType(FilledButton));
    expect(_key('mkt-figures'), findsOneWidget);
  });

  testWidgets('profile offers Marketing to roles that can read something, not to STAFF', (t) async {
    for (final (p, shown) in [(_owner, findsOneWidget), (_viewer, findsOneWidget), (_staff, findsNothing)]) {
      await _pump(t, HomeShell(api: _MarketingOrders(MarketingServer().api), services: FakeServices(), onSignOut: () {}), p: p, size: const Size(400, 1400));
      await _tap(t, _key('tab-profile'));
      expect(_key('open-marketing'), shown, reason: p.role);
    }
  });

  testWidgets('RU, KK, EN in dark at 320dp and 200% text do not overflow', (t) async {
    for (final lang in ['ru', 'kk', 'en']) {
      final server = MarketingServer();
      await _pump(t, MarketingScreen(api: server.api), lang: lang, theme: zangarDarkTheme(), text: 2, size: const Size(320, 568));
      expect(t.takeException(), isNull, reason: lang);
      await _tap(t, _key('mkt-tab-promos'));
      expect(t.takeException(), isNull, reason: lang);
      await t.scrollUntilVisible(_key('mkt-code-c1'), 200, scrollable: find.descendant(of: _key('mkt-promos'), matching: find.byType(Scrollable)));
      await _tap(t, _key('mkt-code-c1'));
      expect(t.takeException(), isNull, reason: lang);
      await t.pageBack().catchError((_) {});
      await _pump(t, MarketingScreen(api: MarketingServer(codes: []).api), lang: lang, theme: zangarDarkTheme(), text: 2, size: const Size(320, 568));
      await _tap(t, _key('mkt-tab-promos'));
      await t.scrollUntilVisible(_key('mkt-new'), 200, scrollable: find.descendant(of: _key('mkt-promos'), matching: find.byType(Scrollable)));
      await _tap(t, _key('mkt-new'));
      expect(t.takeException(), isNull, reason: lang);
    }
  });
}
