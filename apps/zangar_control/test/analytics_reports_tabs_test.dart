import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/analytics/analytics_reports_api.dart';
import 'package:zangar_control/ui/analytics_screen.dart';
import 'package:zangar_control/ui/analytics/analytics_retention_tab.dart' show anaBps;
import 'package:zangar_design/zangar_design.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'onboarding_test.dart' show FakePartners;
import 'orders_test.dart' show FakeOrders;
import 'support/admin_fakes.dart' show FakeAdmin;

class _Reports implements AnalyticsReportsApi {
  final calls = <String>[];
  bool failPreview = false;
  var tpls = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> retention({DateTime? from, DateTime? to}) async {
    calls.add('retention:${to!.difference(from!).inDays}');
    return {
      'funnel': {'serviceViews': 100, 'bookingStarted': 40, 'requests': 20, 'paid': 10, 'completed': 8},
      'previousFunnel': {'serviceViews': 80, 'bookingStarted': 30, 'requests': 10, 'paid': 5, 'completed': 4},
      'rates': {'conversionBps': 2000, 'retention30Bps': null, 'repeatBps': 1250, 'churnBps': 500},
      'previousRates': {'conversionBps': 1250, 'retention30Bps': null, 'repeatBps': null, 'churnBps': null},
      'series': [
        {'day': '2026-12-01', 'views': 1, 'requests': 2, 'repeatOrders': 0, 'newCustomers': 1},
        {'day': '2026-12-02', 'views': 1, 'requests': 5, 'repeatOrders': 1, 'newCustomers': 1},
      ],
      'cohorts': [
        {
          'cohort': '2026-11',
          'customers': 12,
          'retentionBps': {'0': 10000, '7': 2500, '14': null, '30': null, '60': null, '90': null},
        },
      ],
      'hasClientEvents': true,
    };
  }

  final cities = <String?>[];

  @override
  Future<Map<String, dynamic>> preview(ReportParams p) async {
    calls.add('preview:${p.type}:${p.group}:${p.paidOnly}');
    cities.add(p.city);
    if (failPreview) throw Exception('boom');
    return {
      'metrics': [
        {'key': 'orders', 'value': 30, 'previous': 20},
        {'key': 'revenueTenge', 'value': 150000, 'previous': 0},
      ],
      'series': [
        {
          'bucket': '2026-12-01',
          'values': {'orders': 1, 'revenueTenge': 5},
        },
        {
          'bucket': '2026-12-02',
          'values': {'orders': 3, 'revenueTenge': 9},
        },
      ],
    };
  }

  @override
  Future<({Uint8List bytes, bool truncated})> exportCsv(ReportParams p) async {
    calls.add('export:${p.type}');
    return (bytes: Uint8List.fromList('a,b\r\n1,2'.codeUnits), truncated: true);
  }

  @override
  Future<List<Map<String, dynamic>>> templates() async => List.of(tpls);

  @override
  Future<Map<String, dynamic>> saveTemplate(String name, ReportParams p) async {
    calls.add('save:$name:${p.type}');
    final t = {'id': 'tpl-1', 'name': name, 'type': p.type, 'params': p.toTemplateParams()};
    tpls.add(t);
    return t;
  }

  @override
  Future<void> deleteTemplate(String id) async {
    calls.add('delete:$id');
    tpls.removeWhere((t) => t['id'] == id);
  }
}

Future<ControlAccess> _access(Set<String> perms) async {
  final a = ControlAccess(admin: FakeAdmin(perms: perms));
  await a.load();
  return a;
}

Future<void> _pump(
  WidgetTester t,
  _Reports? reports,
  ControlAccess? access, {
  Size size = const Size(1600, 3200),
  double scale = 1,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: zangarLightTheme(),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: AnalyticsScreen(
        api: FakeOrders(),
        catalog: FakeCatalog(),
        partners: FakePartners(),
        reports: reports,
        access: access,
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _open(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

void main() {
  test('anaBps renders basis points and keeps null as a dash', () {
    expect(anaBps(2000), '20%');
    expect(anaBps(1250), '12.5%');
    expect(anaBps(null), '—');
  });

  testWidgets('retention and reports tabs are hidden without ANALYTICS_READ', (t) async {
    await _pump(t, _Reports(), await _access({Perm.adminsManage}));
    expect(find.byKey(const Key('ana-tab-retention')), findsNothing);
    expect(find.byKey(const Key('ana-tab-reports')), findsNothing);
    await _pump(t, null, await _access({Perm.analyticsRead}));
    expect(find.byKey(const Key('ana-tab-reports')), findsNothing);
  });

  testWidgets('retention tab: funnel with previous period, null rate as dash, cohorts, period filter', (t) async {
    final api = _Reports();
    await _pump(t, api, await _access({Perm.analyticsRead}));
    await _open(t, 'ana-tab-retention');
    expect(find.byKey(const Key('ana-retention')), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const Key('kpi-ret-views')), matching: find.textContaining('(80)')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(const Key('kpi-ret-conversion')), matching: find.textContaining('(12.5%)')),
      findsOneWidget,
    );
    expect(find.descendant(of: find.byKey(const Key('kpi-ret-retention')), matching: find.text('—')), findsOneWidget);
    expect(find.byKey(const Key('ana-ret-no-events')), findsNothing);
    await t.tap(find.byKey(const Key('ana-ret-period')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ana-period-90')).last);
    await t.pumpAndSettle();
    expect(api.calls, ['retention:30', 'retention:90']);
  });

  testWidgets('reports tab: preview deltas, filter reload, CSV export copy and truncated notice', (t) async {
    final api = _Reports();
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'] as String;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await _pump(t, api, await _access({Perm.analyticsRead}));
    await _open(t, 'ana-tab-reports');
    expect(find.byKey(const Key('ana-rep-series')), findsOneWidget);
    // The city filter reaches the server.
    await t.tap(find.byKey(const Key('ana-rep-city')));
    await t.pumpAndSettle();
    await t.tap(find.text('Алматы').last);
    await t.pumpAndSettle();
    expect(api.cities.last, 'almaty');
    await t.tap(find.byKey(const Key('ana-rep-type')));
    await t.pumpAndSettle();
    await t.tap(find.text('Финансы').last);
    await t.pumpAndSettle();
    expect(api.calls.last, 'preview:finance:day:false');
    await t.tap(find.byKey(const Key('ana-rep-export')));
    await t.pumpAndSettle();
    expect(api.calls.last, 'export:finance');
    expect(copied, 'a,b\r\n1,2');
    expect(find.byKey(const Key('ana-rep-notice')), findsOneWidget);
    expect(find.textContaining('10 000'), findsOneWidget);
  });

  testWidgets('reports tab: templates save, apply and delete; preview error retries', (t) async {
    final api = _Reports()..failPreview = true;
    await _pump(t, api, await _access({Perm.analyticsRead}));
    await _open(t, 'ana-tab-reports');
    expect(find.byKey(const Key('ana-rep-error')), findsOneWidget);
    api.failPreview = false;
    await t.ensureVisible(find.text('Повторить'));
    await t.pumpAndSettle();
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('ana-rep-error')), findsNothing);
    expect(find.byKey(const Key('ana-rep-no-templates')), findsOneWidget);
    await t.tap(find.byKey(const Key('ana-rep-save')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('ana-rep-template-name')), 'Недельный');
    await t.tap(find.byKey(const Key('ana-rep-template-ok')));
    await t.pumpAndSettle();
    expect(api.calls, contains('save:Недельный:orders'));
    expect(find.byKey(const Key('ana-rep-template-tpl-1')), findsOneWidget);
    // A saved template restores its filters over a changed form.
    await t.tap(find.byKey(const Key('ana-rep-type')));
    await t.pumpAndSettle();
    await t.tap(find.text('Финансы').last);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('ana-rep-template-tpl-1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ana-rep-template-tpl-1')));
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('ana-rep-type')), matching: find.text('Финансы')).hitTestable(), findsNothing);
    expect(api.calls.last, 'preview:orders:day:false');
    await t.ensureVisible(find.byKey(const Key('ana-rep-delete-tpl-1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ana-rep-delete-tpl-1')));
    await t.pumpAndSettle();
    expect(api.calls, contains('delete:tpl-1'));
    expect(find.byKey(const Key('ana-rep-no-templates')), findsOneWidget);
  });

  testWidgets('new tabs fit the narrowest tablet width at 200% without overflow', (t) async {
    final api = _Reports()
      ..tpls = [
        {'id': 'tpl-1', 'name': 'Очень длинное название шаблона отчёта', 'type': 'finance', 'params': {}},
      ];
    await _pump(t, api, await _access({Perm.analyticsRead}), size: const Size(1420, 2800), scale: 2);
    await _open(t, 'ana-tab-retention');
    expect(t.takeException(), isNull);
    await _open(t, 'ana-tab-reports');
    expect(t.takeException(), isNull);
  });

  testWidgets('overview CSV is the server orders report of the chosen period, only with analytics access', (t) async {
    final reports = _Reports();
    await _pump(t, reports, await _access({'ANALYTICS_READ'}));
    await t.tap(find.byKey(const Key('ana-period-90')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ana-csv-90')));
    await t.pump();
    expect(reports.calls, contains('export:orders'));

    await _pump(t, _Reports(), await _access({}));
    expect(find.byKey(const Key('ana-csv-30')), findsNothing);
    expect(find.byKey(const Key('ana-csv-90')), findsNothing);
  });
}
