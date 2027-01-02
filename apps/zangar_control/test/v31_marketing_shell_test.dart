import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart' show ControlAccess;
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/marketing/banners_api.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_shell.dart';
import 'package:zangar_design/zangar_design.dart';

import 'onboarding_test.dart' show FakePartners;
import 'support/admin_fakes.dart' show setView;
import 'support/notice_fakes.dart';
import 'support/ops_server.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'ui_test.dart' show FakeApi, dispute;

/// The phone composition of Marketing inside the real shell: root bar on the overview (Figma 9615:422269), back bar and
/// two chips on the promo code and campaign lists (9630:426787, 9630:427459). All data here is test data.
const _promos = {
  'items': [
    {'id': 'p1', 'code': 'UBORKA10', 'kind': 'percent', 'value': 10, 'audienceRule': 'any', 'minOrderTenge': 8000, 'totalLimit': 200, 'perUserLimit': 1, 'used': 54, 'budgetTenge': 100000, 'spentTenge': 62000, 'startsAt': '2026-12-31T00:00:00', 'endsAt': '2027-01-10T23:59:00', 'status': 'active'},
  ],
  'total': 1,
  'counts': {'active': 1, 'scheduled': 0, 'completed': 0, 'disabled': 0},
  'offset': 0,
  'limit': 10,
};

const _campaigns = {
  'page': {
    'items': [
      {'id': 'c2', 'name': 'Новогодняя уборка', 'objective': 'acquisition', 'channel': 'email', 'status': 'DRAFT', 'approvalStatus': 'not_submitted', 'budgetTotalTenge': 200000, 'spentTenge': 0, 'views': 0, 'orders': 0},
      {'id': 'c3', 'name': 'Осенний ремонт', 'objective': 'retention', 'channel': 'email', 'status': 'DRAFT', 'approvalStatus': 'not_submitted', 'budgetTotalTenge': 80000, 'spentTenge': 0, 'views': 0, 'orders': 0},
    ],
    'total': 2,
    'counts': {'DRAFT': 2},
    'offset': 0,
    'limit': 10,
  },
  'totals': {'budgetTotalTenge': 280000, 'spentTenge': 0},
};

BannersApi _banners(OpsServer server, {bool promosOff = false}) => HttpBannersApi(
  baseUrl: 'https://test.invalid',
  send: (build) async {
    final path = (build() as http.Request).url.path;
    http.Response json(Object body) => http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    if (path.endsWith('/marketing/promos/page')) {
      return promosOff ? http.Response('{"code":"feature_disabled"}', 404) : json(_promos);
    }
    if (path.endsWith('/marketing/campaigns/page')) return json(_campaigns);
    if (path.contains('/marketing/')) return server.send(build);
    return json(const []);
  },
);

Widget _shell(OpsServer server, ControlAccess access, {bool promosOff = false}) => AccessScope(
  access: access,
  child: ControlShell(
    api: FakeApi([dispute()]),
    partners: FakePartners(),
    support: FakeSupport(),
    banners: _banners(server, promosOff: promosOff),
    orders: FakeNoticeOrders(),
    access: access,
    settings: AppSettings(),
    onSignOut: () {},
  ),
);

ControlAccess _operator() => ControlAccess()
  ..me = (subject: 'op', role: 'test', bootstrap: false, permissions: {'MARKETING_READ', 'MARKETING_WRITE', 'MARKETING_BUDGET', 'ORDERS_READ', 'DISPUTES_READ'});

Future<void> _tap(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _open(WidgetTester t) async {
  await _tap(t, 'tab-more');
  await _tap(t, 'tab-marketing');
}

Future<void> _pump(WidgetTester t, OpsServer server, {Size size = const Size(390, 844), bool promosOff = false}) async {
  await setView(t, size);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: _shell(server, _operator(), promosOff: promosOff),
    ),
  );
  await t.pumpAndSettle();
}

String _title(WidgetTester t) => t.widget<Text>(find.byKey(const Key('shell-title'))).data!;

Finder _key(String key) => find.byKey(Key(key));

void main() {
  testWidgets('overview keeps the root bar, the drawn chips first and every other part', (t) async {
    await _pump(t, OpsServer());
    await _open(t);
    expect(_title(t), 'Маркетинг');
    expect(_key('header-bell'), findsOneWidget);
    expect(_key('shell-back'), findsNothing);
    expect(_key('stop-engage'), findsNothing);
    expect(find.text('Последние 30 дней · экстренная остановка снята'), findsOneWidget);
    double left(int i) => t.getTopLeft(_key('mkt-tab-$i')).dx;
    expect([left(0), left(2), left(3), left(4), left(5)], orderedEquals([left(0), left(2), left(3), left(4), left(5)]..sort()));
    for (var i = 0; i <= 17; i++) {
      // Banners are a tab of the Home screen section for an operator who can open it.
      if (i != 8 && i != 1) expect(_key('mkt-tab-$i'), findsOneWidget, reason: 'part $i');
    }
    await _tap(t, 'mkt-tab-5');
    expect(_title(t), 'Маркетинг');
    expect(_key('stop-engage'), findsOneWidget);
  });

  for (final (part, title) in [(2, 'Промокоды'), (3, 'Кампании')]) {
    testWidgets('$title: back bar, two chips, no stop control while off; Back returns to the overview', (t) async {
      await _pump(t, OpsServer());
      await _open(t);
      await _tap(t, 'mkt-tab-$part');
      expect(_title(t), title);
      expect(_key('shell-back'), findsOneWidget);
      expect(find.byWidgetPredicate((w) => '${w.key}'.startsWith("[<'mkt-tab-")), findsNWidgets(2));
      expect(_key('stop-bar'), findsNothing);
      expect(_key('header-bell'), findsNothing);
      expect(_key('tab-more'), findsOneWidget);
      await _tap(t, 'shell-back');
      expect(_title(t), 'Маркетинг');
      expect(_key('mkt-dashboard'), findsOneWidget);

      await _tap(t, 'mkt-tab-$part');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(_title(t), 'Маркетинг');
      expect(_key('mkt-dashboard'), findsOneWidget);
    });
  }

  for (final size in const [Size(390, 844), Size(1440, 900)]) {
    testWidgets('a list whose flag is off says so, not that loading failed (${size.width.toInt()})', (t) async {
      await _pump(t, OpsServer(), size: size, promosOff: true);
      if (size.width < 700) {
        await _open(t);
      } else {
        await _tap(t, 'tab-marketing');
      }
      await _tap(t, 'mkt-tab-2');
      expect(find.text('Раздел выключен'), findsOneWidget);
      expect(find.text('Не удалось загрузить данные'), findsNothing);
    });
  }

  testWidgets('an engaged emergency stop stays on the lists', (t) async {
    await _pump(t, OpsServer()..stopped = true);
    await _open(t);
    await _tap(t, 'mkt-tab-3');
    expect(_key('stop-bar'), findsOneWidget);
  });

  testWidgets('another section keeps its own bar, and the list keeps its back bar', (t) async {
    await _pump(t, OpsServer());
    await _open(t);
    await _tap(t, 'mkt-tab-2');
    await _tap(t, 'tab-more');
    await _tap(t, 'tab-settings');
    expect(_title(t), 'Настройки');
    expect(_key('shell-back'), findsNothing);
    await _open(t);
    expect(_title(t), 'Промокоды');
  });

  testWidgets('wide layout has no back bar, all chips in order and the stop control', (t) async {
    await _pump(t, OpsServer(), size: const Size(1440, 900));
    await _tap(t, 'tab-marketing');
    await _tap(t, 'mkt-tab-2');
    expect(_key('shell-back'), findsNothing);
    expect(_key('mkt-tab-0'), findsOneWidget);
    expect(_key('mkt-tab-1'), findsNothing);
    expect(_key('stop-engage'), findsNothing);
    await _tap(t, 'mkt-tab-5');
    expect(_key('stop-engage'), findsOneWidget);
  });

  testWidgets('capture the marketing phone shell', skip: !shotsEnabled, (t) async {
    Future<void> shot(String name, List<String> taps, {ThemeMode mode = ThemeMode.light, bool stopped = false}) async {
      await t.pumpWidget(const SizedBox());
      await captureScreen(t, name, KeyedSubtree(key: ValueKey(name), child: _shell(OpsServer()..stopped = stopped, _operator())), logical: const Size(390, 844), mode: mode, settle: (t) async {
        await t.pumpAndSettle();
        await _open(t);
        for (final k in taps) {
          await _tap(t, k);
        }
      });
    }

    await shot('overview', []);
    await shot('banners', ['mkt-tab-1']);
    await shot('promos', ['mkt-tab-2']);
    await shot('promos-dark', ['mkt-tab-2'], mode: ThemeMode.dark);
    await shot('campaigns', ['mkt-tab-3']);
    await shot('campaigns-stopped', ['mkt-tab-3'], stopped: true);
  });
}
