import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/ui/client_theme.dart';
import 'package:zangar_client/payments/payment_screen.dart';
import 'package:zangar_client/payments/payments_api.dart';
import 'package:zangar_client/ui/strings_booking.dart' show formatPrice;

import 'support/direct_payments_server.dart';
import 'support/shot.dart';

/// Promo code on the direct payment screen: every amount shown is the fake server's answer.
void main() {
  Widget app(Widget home, GlobalKey key, {bool dark = false}) => RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: clientTheme(Brightness.light),
          darkTheme: clientTheme(Brightness.dark),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: home,
        ),
      );

  Widget screen(PaymentsApi api) => PaymentScreen(api: api, orderId: 'o1', orderNumber: 'Z-100043', amountTenge: 6000, serviceTitle: 'Установка смесителя');

  testWidgets('apply, show the discounted total, remove; a refused code is explained', (t) async {
    if (shotsEnabled) await loadShotFonts();
    t.view.physicalSize = shotLogical * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final server = DirectPaymentsServer()
      ..amount = 6000
      ..promoCodes = true;
    final key = GlobalKey();
    await t.pumpWidget(app(screen(server.backend), key));
    await t.pumpAndSettle();
    if (shotsEnabled) await shotOf(t, key, 'promo-empty');

    await t.scrollUntilVisible(find.byKey(const Key('promo-open')), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.byKey(const Key('promo-open')));
    await t.tap(find.byKey(const Key('promo-open')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('promo-field')), 'nope');
    await t.ensureVisible(find.byKey(const Key('promo-apply')));
    await t.tap(find.byKey(const Key('promo-apply')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('promo-error')), findsOneWidget);
    expect(find.text('Такого промокода нет.'), findsOneWidget);

    await t.enterText(find.byKey(const Key('promo-field')), 'sale10');
    await t.tap(find.byKey(const Key('promo-apply')));
    await t.pumpAndSettle();
    expect(find.text('Промокод SALE10 применён'), findsOneWidget);
    expect(find.byKey(const Key('pay-discount')), findsOneWidget);
    expect(find.text('−${formatPrice(600)}'), findsWidgets);
    expect(find.text(formatPrice(5400)), findsOneWidget);
    if (shotsEnabled) await shotOf(t, key, 'promo-applied');

    await t.ensureVisible(find.byKey(const Key('promo-remove')));
    await t.tap(find.byKey(const Key('promo-remove')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pay-discount')), findsNothing);
    await t.scrollUntilVisible(find.byKey(const Key('promo-open')), -100, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('promo-open')), findsOneWidget);
  });

  testWidgets('no code field when the server does not offer codes', (t) async {
    final server = DirectPaymentsServer()..amount = 6000;
    await t.pumpWidget(app(screen(server.backend), GlobalKey()));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('promo-card')), findsNothing);
  });
}
