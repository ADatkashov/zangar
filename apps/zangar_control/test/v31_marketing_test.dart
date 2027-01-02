import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/marketing/marketing_center_api.dart';
import 'package:zangar_control/ui/marketing_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'marketing_center_wired_test.dart' show FakeCenter;
import 'marketing_test.dart' show FakeBanners;
import 'promo_screens_test.dart' show FakePromos;

class _Periods extends FakeCenter {
  final ranges = <int?>[];

  @override
  Future<MarketingDashboard> dashboard({DateTime? from, DateTime? to}) {
    ranges.add(from == null || to == null ? null : to.difference(from).inDays);
    return super.dashboard(from: from, to: to);
  }
}

Future<void> _pump(WidgetTester t, FakeCenter center) async {
  t.view.physicalSize = const Size(1184, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    theme: zangarLightTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: MarketingScreen(api: FakeBanners(), center: center, promoEdit: FakePromos()),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('overview: the period filter reads the chosen days, the default leaves it to the server', (t) async {
    final center = _Periods();
    await _pump(t, center);
    await t.tap(find.byKey(const Key('mc-period-menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('mc-period-7')));
    await t.pumpAndSettle();
    await t.fling(find.byKey(const Key('mc-dash-scroll')), const Offset(0, 400), 1000);
    await t.pumpAndSettle();
    expect(center.ranges, [null, 7, 7], reason: 'pull to refresh keeps the period');
  });

  testWidgets('promo codes: on a wide screen a row fills the side panel, whose button opens the card', (t) async {
    await _pump(t, FakeCenter());
    await t.tap(find.byKey(const Key('mkt-tab-2')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('mp-panel')), findsOneWidget);
    await t.tap(find.byKey(const Key('mp-row-p1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pr-back')), findsNothing);
    await t.tap(find.byKey(const Key('mp-open')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pr-back')), findsOneWidget);
  });
}
