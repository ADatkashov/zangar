import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/marketing/marketing_center_api.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/admin/access_scope.dart';
import 'package:zangar_control/ui/marketing_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'marketing_test.dart' show FakeBanners;

class FakeCenter implements MarketingCenterApi {
  Object? dashError;
  final queries = <String>[];
  final kinds = <String>[];

  @override
  Future<MarketingDashboard> dashboard({DateTime? from, DateTime? to}) async {
    if (dashError != null) throw dashError!;
    return parseMarketingDashboard({
      'kpis': {
        'impressions': {'value': 1200, 'previous': 1000},
        'clicks': {'value': 90, 'previous': 0},
        'marketingOrders': {'value': 10, 'previous': 8},
        'promoUses': {'value': 4, 'previous': 4},
        'conversionBps': 1111,
        'previousConversionBps': null,
      },
      'series': [
        {'day': '2026-12-01', 'impressions': 5, 'clicks': 2, 'orders': 1},
        {'day': '2026-12-02', 'impressions': 7, 'clicks': 3, 'orders': 2},
      ],
      'sources': [
        {'key': 'banner', 'orders': 6},
        {'key': 'promo', 'orders': 4},
      ],
      'banners': [
        {'id': 'b1', 'title': 'Бытовой ремонт', 'hasImage': true, 'impressions': 500, 'clicks': 50, 'ctrBps': 1000},
      ],
      'activities': [
        {'at': '2026-12-13T14:20:00', 'type': 'promo', 'title': 'HOME10', 'result': 'active'},
      ],
      'unavailable': [
        {'metric': 'banner_orders', 'reason': 'attribution_not_collected'},
      ],
    });
  }

  @override
  Future<MktPage<MktPromoRow>> promos({String status = '', String kind = '', String q = '', int offset = 0, int limit = 20}) async {
    queries.add('promos:$status:$q:$offset');
    kinds.add(kind);
    return parsePromoPage({
      'items': [
        {'id': 'p1', 'code': 'HOME10', 'kind': 'percent', 'value': 10, 'audienceRule': 'all', 'serviceCode': null, 'minOrderTenge': 0, 'totalLimit': 500, 'perUserLimit': 1, 'used': 7, 'budgetTenge': null, 'spentTenge': 0, 'startsAt': '2026-12-01T00:00:00', 'endsAt': '2026-12-31T00:00:00', 'status': 'active'},
      ],
      'total': 1,
      'counts': {'active': 1, 'scheduled': 0, 'completed': 0, 'disabled': 0},
      'offset': 0,
      'limit': 10,
    });
  }

  @override
  Future<MktCampaignPage> campaigns({String status = '', String channel = '', String objective = '', String q = '', int offset = 0, int limit = 20}) async => parseCampaignPage({
    'page': {
      'items': [
        {'id': 'c1', 'name': 'Ремонт без забот', 'objective': 'orders', 'channel': 'push', 'status': 'ACTIVE', 'approvalStatus': 'approved', 'startsAt': '2026-12-15T00:00:00', 'endsAt': null, 'budgetTotalTenge': 1500000, 'spentTenge': 820000, 'views': 4210, 'orders': 287},
      ],
      'total': 1,
      'counts': {'ACTIVE': 1, 'DRAFT': 0},
      'offset': 0,
      'limit': 10,
    },
    'totals': {'budgetTotalTenge': 1500000, 'spentTenge': 820000},
  });

  @override
  Future<MktMailingPage> mailings({String channel = '', String status = '', String q = '', int offset = 0, int limit = 20}) async {
    queries.add('mailings:$channel');
    return parseMailingPage({
      'page': {
        'items': [
          {'id': 'm1', 'name': 'Скидка на уборку', 'channel': 'push', 'status': 'COMPLETED', 'approvalStatus': 'approved', 'startsAt': '2026-12-15T10:00:00', 'audience': 'clients', 'sent': 53, 'failed': 1, 'noDevice': 2, 'opened': 24, 'deliverable': true},
          {'id': 'm2', 'name': 'Новогодние акции', 'channel': 'email', 'status': 'DRAFT', 'approvalStatus': 'draft', 'startsAt': null, 'audience': null, 'sent': 0, 'failed': 0, 'noDevice': 0, 'opened': 0, 'deliverable': false},
        ],
        'total': 2,
        'counts': {'push': 1, 'sms': 0, 'email': 1},
        'offset': 0,
        'limit': 10,
      },
      'totals': {'sent': 53, 'failed': 1, 'opened': 24, 'openRateBps': null},
      'unavailable': ['delivered'],
    });
  }
}

Future<void> _pump(WidgetTester t, FakeCenter c, {Size size = const Size(1100, 1800), Set<String>? perms}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: perms == null
        ? MarketingScreen(api: FakeBanners(), center: c)
        : AccessScope(
            access: ControlAccess()..me = (subject: 'op', role: 'test', bootstrap: false, permissions: perms),
            child: MarketingScreen(api: FakeBanners(), center: c),
          ),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('dashboard: server KPIs, sources, banners and the unavailable note, as frame 127:249481 draws them', (t) async {
    await _pump(t, FakeCenter());
    expect(find.byKey(const Key('mc-kpi-impressions')), findsOneWidget);
    expect(find.textContaining('+20.0%'), findsNothing);
    expect(find.textContaining('11.1%'), findsOneWidget); // conversion
    expect(find.byKey(const Key('mc-banner-b1')), findsOneWidget);
    expect(find.byKey(const Key('mc-src-banner')), findsOneWidget);
    expect(find.textContaining('60.0%'), findsNothing);
    expect(find.byKey(const Key('mc-unavailable')), findsOneWidget);
    expect(find.textContaining('attribution_not_collected'), findsNothing);
    expect(find.byKey(const Key('mc-metric-clicks')), findsNothing);
    expect(find.byKey(const Key('mc-activities')), findsNothing);
    expect(find.byKey(const Key('mkt-refresh')), findsNothing);
  });

  testWidgets('dashboard failure shows Retry', (t) async {
    final c = FakeCenter()..dashError = const ControlApiException(500, 'x', null);
    await _pump(t, c);
    expect(find.byKey(const Key('mc-error')), findsOneWidget);
    c.dashError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('mc-kpi-orders')), findsOneWidget);
  });

  testWidgets('promos: code-only rows with server status and type filtering', (t) async {
    final c = FakeCenter();
    await _pump(t, c);
    await t.tap(find.byKey(const Key('mkt-tab-2')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('mp-row-p1')), findsOneWidget);
    expect(find.text('HOME10'), findsOneWidget);
    expect(find.byKey(const Key('mkt-create')), findsNothing); // banner create belongs to the banners tab
    await t.tap(find.byKey(const Key('mp-st-active')));
    await t.pumpAndSettle();
    expect(c.queries.last, 'promos:active::0');
    await t.tap(find.byKey(const Key('mp-kind-fixed')));
    await t.pumpAndSettle();
    expect(c.kinds.last, 'fixed');
  });

  testWidgets('campaigns: budget, spend, views and orders from the server', (t) async {
    await _pump(t, FakeCenter());
    await t.tap(find.byKey(const Key('mkt-tab-3')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('mk-row-c1')), findsOneWidget);
    // Frame 127:249545: the table only.
    for (final k in ['mk-search', 'mk-st-all', 'mk-kpi-total', 'mkt-refresh']) {
      expect(find.byKey(Key(k)), findsNothing, reason: k);
    }
    expect(find.textContaining('820 000 ₸'), findsWidgets);
    expect(find.byKey(const Key('mk-note')), findsOneWidget);
  });

  testWidgets('mailings: email row shows no metrics and the absence note; chips filter by channel', (t) async {
    final c = FakeCenter();
    await _pump(t, c);
    await t.tap(find.byKey(const Key('mkt-tab-4')));
    await t.pumpAndSettle();
    expect(find.textContaining('Отправлено: 53'), findsWidgets);
    expect(find.textContaining('нет метрик'), findsOneWidget);
    expect(find.byKey(const Key('mm-note')), findsOneWidget);
    await t.tap(find.byKey(const Key('mm-st-email')));
    await t.pumpAndSettle();
    expect(c.queries.last, 'mailings:email');
  });

  testWidgets('banners stay in Marketing only for an operator without the Home screen', (t) async {
    await _pump(t, FakeCenter(), perms: {'ORDERS_READ', 'MARKETING_READ', 'MARKETING_WRITE'});
    expect(find.byKey(const Key('mkt-tab-1')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await _pump(t, FakeCenter(), perms: {'MARKETING_READ', 'MARKETING_WRITE'});
    await t.tap(find.byKey(const Key('mkt-tab-1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('mkt-create')), findsOneWidget);
    expect(find.byKey(const Key('banner-b1')), findsOneWidget);
  });

  testWidgets('compact dashboard has no overflow', (t) async {
    await _pump(t, FakeCenter(), size: const Size(360, 780));
    expect(t.takeException(), isNull);
  });
}
