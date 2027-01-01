import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/disputes/models.dart' show ControlApiException;
import 'package:zangar_control/marketing/marketing_center_api.dart';
import 'package:zangar_control/marketing/ops/marketing_ops.dart';
import 'package:zangar_control/shell/control_phone_bar.dart';
import 'package:zangar_control/shell/shell_layout.dart';
import 'package:zangar_control/ui/form_page.dart';
import 'package:zangar_control/ui/marketing/ops/campaign_detail_screen.dart';
import 'package:zangar_control/ui/marketing/ops/campaign_form.dart';
import 'package:zangar_control/ui/marketing/promo_card_screen.dart';
import 'package:zangar_control/ui/marketing/promo_form.dart';
import 'package:zangar_control/ui/marketing/promo_model.dart';
import 'package:zangar_control/ui/marketing_screen.dart';

import 'marketing_center_wired_test.dart' show FakeCenter;
import 'marketing_test.dart' show FakeBanners;
import 'promo_screens_test.dart' show FakePromos;
import 'support/ops_server.dart';
import 'support/shot.dart';

/// Opt-in captures of the phone promo code and campaign screens (Figma 9630:426786, dark 9630:431734). All data here
/// is test data.
class _Center extends FakeCenter {
  _Center({this.none = false, this.broken = false});
  final bool none, broken;

  @override
  Future<MktPage<MktPromoRow>> promos({String status = '', String kind = '', String q = '', int offset = 0, int limit = 20}) async {
    if (broken) throw const ControlApiException(500, 'internal', null);
    return parsePromoPage({
      'items': [
        if (!none)
          {'id': 'p1', 'code': 'UBORKA10', 'kind': 'percent', 'value': 10, 'audienceRule': 'any', 'minOrderTenge': 8000, 'totalLimit': 200, 'perUserLimit': 1, 'used': 54, 'budgetTenge': 100000, 'spentTenge': 62000, 'startsAt': '2026-12-31T00:00:00', 'endsAt': '2027-01-10T23:59:00', 'status': 'active'},
      ],
      'total': none ? 0 : 1,
      'counts': {'active': none ? 0 : 1, 'scheduled': 0, 'completed': 0, 'disabled': 0},
      'offset': 0,
      'limit': 10,
    });
  }

  @override
  Future<MktCampaignPage> campaigns({String status = '', String channel = '', String objective = '', String q = '', int offset = 0, int limit = 20}) async {
    if (broken) throw const ControlApiException(500, 'internal', null);
    return parseCampaignPage({
      'page': {
        'items': [
          if (!none) ...[
            {'id': 'c2', 'name': 'Новогодняя уборка', 'objective': 'acquisition', 'channel': 'email', 'status': 'DRAFT', 'approvalStatus': 'not_submitted', 'budgetTotalTenge': 200000, 'spentTenge': 0, 'views': 0, 'orders': 0},
            {'id': 'c3', 'name': 'Осенний ремонт', 'objective': 'retention', 'channel': 'email', 'status': 'DRAFT', 'approvalStatus': 'not_submitted', 'budgetTotalTenge': 80000, 'spentTenge': 0, 'views': 0, 'orders': 0},
          ],
        ],
        'total': none ? 0 : 2,
        'counts': {'DRAFT': none ? 0 : 2},
        'offset': 0,
        'limit': 10,
      },
      'totals': {'budgetTotalTenge': 280000, 'spentTenge': 0},
    });
  }
}

Map<String, Object?> _campaign({String status = 'DRAFT', String approval = 'not_submitted', bool dated = true}) => {
  ...campaignFixture(channel: 'email', status: status, approval: approval),
  'name': 'Новогодняя уборка',
  'budgetDailyTenge': 10000,
  if (!dated) ...{'startsAt': null, 'endsAt': null},
};

const MktCampaignRow _row = (
  id: 'c2', name: 'Новогодняя уборка', objective: 'acquisition', channel: 'email', status: 'DRAFT', approvalStatus: 'not_submitted',
  startsAt: null, endsAt: null, budgetTotalTenge: 200000, spentTenge: 0, views: 0, orders: 0,
);

void main() {
  const phone = Size(390, 844);

  Widget shell(MarketingCenterApi center) => Builder(
    builder: (context) => Scaffold(
      appBar: controlPhoneBar(context, title: 'Маркетинг'),
      bottomNavigationBar: const SizedBox(height: 80),
      body: ShellTitle(child: MarketingScreen(api: FakeBanners(), center: center, promoEdit: FakePromos())),
    ),
  );

  Future<void> tapKey(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  Future<void> shot(WidgetTester t, String name, Widget screen, {List<String> taps = const [], ThemeMode mode = ThemeMode.light, Size size = phone}) async {
    await t.pumpWidget(const SizedBox());
    await captureScreen(t, name, KeyedSubtree(key: ValueKey(name), child: screen), logical: size, mode: mode, settle: (t) async {
      await t.pumpAndSettle();
      for (final k in taps) {
        await tapKey(t, k);
      }
    });
  }

  testWidgets('capture promo lists and card', skip: !shotsEnabled, (t) async {
    await shot(t, 'overview', shell(_Center()));
    await shot(t, 'promos', shell(_Center()), taps: ['mkt-tab-2']);
    await shot(t, 'promos-dark', shell(_Center()), taps: ['mkt-tab-2'], mode: ThemeMode.dark);
    await shot(t, 'promos-empty', shell(_Center(none: true)), taps: ['mkt-tab-2']);
    await shot(t, 'promos-error', shell(_Center(broken: true)), taps: ['mkt-tab-2']);
    await shot(t, 'promo-card', PromoCardScreen(api: FakePromos(), id: 'p1'));
    await shot(t, 'promo-card-off', PromoCardScreen(api: FakePromos(active: false), id: 'p1'), mode: ThemeMode.dark);
    await shot(t, 'promo-deactivate', PromoCardScreen(api: FakePromos(), id: 'p1'), taps: ['pr-deactivate']);
    final p = PromoCard(await FakePromos(redemptions: 3).get('p1'));
    await shot(t, 'promo-new', FormPage(form: PromoForm(api: FakePromos()), phoneTitle: 'Новый промокод'));
    await shot(t, 'promo-edit', FormPage(form: PromoForm(api: FakePromos(redemptions: 3), promo: p), phoneTitle: 'Редактировать промокод'));
  });

  testWidgets('capture campaign screens', skip: !shotsEnabled, (t) async {
    await shot(t, 'campaigns', shell(OpsServer().center()), taps: ['mkt-tab-3']);
    await shot(t, 'campaigns-empty', shell((OpsServer()..empty = true).center()), taps: ['mkt-tab-3']);
    await shot(t, 'campaigns-error', shell((OpsServer()..fail['GET /campaigns/page'] = (500, 'internal')).center()), taps: ['mkt-tab-3']);
    Widget detail(Map<String, Object?> c) => CampaignDetailScreen(ops: MarketingOps.of((OpsServer()..campaign = c).center())!, row: _row);
    await shot(t, 'campaign-draft', detail(_campaign()));
    await shot(t, 'campaign-pending', detail(_campaign(approval: 'pending')));
    await shot(t, 'campaign-approved', detail(_campaign(approval: 'approved')));
    await shot(t, 'campaign-active', detail(_campaign(status: 'ACTIVE', approval: 'approved')), mode: ThemeMode.dark);
    await shot(t, 'campaign-undated', detail(_campaign(dated: false)));
    await shot(t, 'campaign-approve-dialog', detail(_campaign(approval: 'pending')), taps: ['campaign-approve']);
    await shot(t, 'campaign-submit-dialog', detail(_campaign()), taps: ['campaign-submit']);
    final ops = MarketingOps.of((OpsServer()..campaign = _campaign()).center())!;
    await shot(t, 'campaign-new', FormPage(form: CampaignForm(ops: ops), phoneTitle: 'Создать кампанию'));
    await shot(t, 'campaign-edit', FormPage(form: CampaignForm(ops: ops, campaign: await ops.campaigns.get('c2')), phoneTitle: 'Изменить кампанию'));
  });
}
