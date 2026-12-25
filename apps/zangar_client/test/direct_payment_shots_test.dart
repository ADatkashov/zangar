import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/payments/payment_detail_screen.dart';
import 'package:zangar_client/payments/payment_history_screen.dart';
import 'package:zangar_client/payments/payment_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'support/direct_payments_server.dart';
import 'support/shot.dart';

/// Opt-in Direct Payment captures against design/home-services/client refs 09 and 21 (see support/shot.dart).
void main() {
  Future<void> capture(WidgetTester t, String name, Widget screen, {bool dark = false}) async {
    await loadShotFonts();
    t.view.physicalSize = shotLogical * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    phoneChrome(t);
    final key = GlobalKey();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: zangarLightTheme(bundledFonts: true),
        darkTheme: zangarDarkTheme(bundledFonts: true),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: screen,
      ),
    ));
    await shotOf(t, key, name);
  }

  testWidgets('direct payment states', skip: !shotsEnabled, (t) async {
    final s = DirectPaymentsServer()
      ..amount = 6000
      ..methods = [
        {'kind': 'kaspi_qr', 'instructions': 'QR-код покажет мастер. Получатель: ТОО «Мастер Сервис».'},
        {'kind': 'remote', 'instructions': null},
        {'kind': 'cash', 'instructions': null},
        {'kind': 'card_pos', 'instructions': null},
      ];
    Widget pay() => PaymentScreen(
          api: s.backend,
          orderId: 'o1',
          orderNumber: 'Z-100043',
          amountTenge: 6000,
          serviceTitle: 'Установка смесителя',
          serviceCategory: 'Сантехника',
          slotLabel: 'Завтра, 9 дек., 18:00 – 20:00',
          streetLabel: 'ул. Сатпаева, 24, кв. 56',
        );
    for (final dark in [false, true]) {
      final tone = dark ? 'dark' : 'light';
      s.payment = null;
      await capture(t, 'direct-choose-$tone', pay(), dark: dark);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -520));
      await t.pumpAndSettle();
      await shotOf(t, _boundary(t), 'direct-choose-scrolled-$tone');
      s.payment = s.intent('created', method: 'kaspi_qr', extra: {'rejectionReason': 'Деньги не поступили'});
      await capture(t, 'direct-rejected-$tone', pay(), dark: dark);
      s.payment = s.intent('processing', method: 'kaspi_qr');
      await capture(t, 'direct-awaiting-$tone', pay(), dark: dark);
      s.payment = s.intent('succeeded', extra: {'openReturns': 1});
      await capture(t, 'direct-confirmed-$tone', pay(), dark: dark);
      s
        ..returns = [s.returnOf('sent')]
        ..history = [
          {'type': 'payment.claimed', 'at': '2026-12-12T10:05:00+05:00', 'actorRole': 'consumer', 'amountTenge': 6000, 'reason': null},
          {'type': 'payment.confirmed', 'at': '2026-12-12T11:00:00+05:00', 'actorRole': 'business', 'amountTenge': 6000, 'reason': null},
        ];
      await capture(t, 'direct-history-$tone', PaymentHistoryScreen(api: s.backend), dark: dark);
      await capture(t, 'direct-detail-$tone', PaymentDetailScreen(api: s.backend, intentId: 'i1'), dark: dark);
    }
  });
}

GlobalKey _boundary(WidgetTester t) => t.widget<RepaintBoundary>(find.byType(RepaintBoundary).first).key! as GlobalKey;
