import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/ui/catalog_screen.dart';
import 'package:zangar_control/ui/geography_screen.dart';
import 'package:zangar_control/ui/marketing/promo_card_screen.dart';
import 'package:zangar_control/ui/marketing/promo_form.dart';
import 'package:zangar_control/ui/marketing/promo_model.dart';
import 'package:zangar_control/ui/marketing_screen.dart';

import 'catalog_test.dart' show FakeCatalog;
import 'marketing_center_wired_test.dart' show FakeCenter;
import 'marketing_test.dart' show FakeBanners;
import 'promo_screens_test.dart' show FakePromos;
import 'support/shot.dart';

/// Opt-in design captures (ZANGAR_SHOTS, ZANGAR_FONTS, ZANGAR_DESIGN_FONTS): catalog, geography, marketing and promo 085/086.
void main() {
  const wide = Size(1672, 941);
  const phone = Size(390, 844);
  Widget marketing() => Scaffold(body: MarketingScreen(api: FakeBanners(), center: FakeCenter(), promoEdit: FakePromos()));
  Future<void> Function(WidgetTester) tap(String key) => (t) async {
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  };
  Future<PromoCard> card() async => PromoCard(await FakePromos().get('p1'));

  testWidgets('capture mkt', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'mkt-dashboard-phone', marketing(), logical: phone);
    await captureScreen(t, 'mkt-promos-phone', MarketingScreen(key: const Key('b'), api: FakeBanners(), center: FakeCenter(), promoEdit: FakePromos()), logical: phone, settle: tap('mkt-tab-2'));
  });
  testWidgets('capture promo', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'promo-card-phone', PromoCardScreen(api: FakePromos(), id: 'p1'), logical: phone);
    final p = await card();
    await captureScreen(t, 'promo-form-phone', Scaffold(body: PromoForm(api: FakePromos(), promo: p)), logical: phone);
    await captureScreen(t, 'promo-form-wide', Scaffold(body: Center(child: SizedBox(width: 820, child: PromoForm(key: const Key('w'), api: FakePromos(), promo: p)))), logical: wide);
  });
  testWidgets('capture catalog geography', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'catalog-phone', Scaffold(body: CatalogScreen(catalog: FakeCatalog())), logical: phone);
    await captureScreen(t, 'geography-phone', Scaffold(body: GeographyScreen(api: FakeCatalog())), logical: phone);
  });
}
