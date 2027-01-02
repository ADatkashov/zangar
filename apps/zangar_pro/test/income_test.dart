import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/app.dart' show proLightTheme;
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/ui/pro_kit.dart';

import 'support/fake_jobs.dart';
import 'support/shot.dart';

FakeApi _api({PaymentStatus status = PaymentStatus.succeeded}) {
  final now = CityTime.now();
  final today = DateTime(now.year, now.month, now.day, 10);
  return FakeApi([
    job(JobStatus.completed, id: 'done', title: 'Чистка кондиционера', slot: today),
    job(JobStatus.accepted, id: 'ahead', title: 'Замена розетки', slot: today.add(const Duration(hours: 2))),
  ])..paymentData = OrderPayment(
    amountTenge: 8000,
    payment: Payment(status: status, amountTenge: 8000, confirmedAt: today),
  );
}

Widget _shell(FakeApi api) => ProShell(api: api, settings: AppSettings(), onSignOut: () {});

Future<void> _open(WidgetTester t, FakeApi api) async {
  t.view.physicalSize = const Size(800, 2000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: proLightTheme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: _shell(api),
    ),
  );
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('tab-income')));
  await t.pumpAndSettle();
}

String _total(WidgetTester t) => t.widget<Text>(find.byKey(const Key('income-total'))).data!;

void main() {
  testWidgets('income sums confirmed payments of completed orders only', (t) async {
    final api = _api();
    await _open(t, api);
    expect(_total(t), ProKit.money(8000));
    expect(find.byKey(const Key('income-done')), findsOneWidget);
    expect(find.byKey(const Key('income-ahead')), findsNothing);
    expect(api.paymentReads, 2, reason: 'only the completed order is asked: once by the home tab, once by income');
  });

  testWidgets('an unconfirmed payment is not income', (t) async {
    await _open(t, _api(status: PaymentStatus.processing));
    // V3.1 empty month: no figure at all, the honest «no confirmed payments».
    expect(find.byKey(const Key('income-total')), findsNothing);
    expect(find.text('Нет подтверждённых оплат'), findsOneWidget);
    expect(find.byKey(const Key('income-done')), findsNothing);
  });

  testWidgets('a failed load says so and retries', (t) async {
    final api = _api()..paymentError = StateError('down');
    await _open(t, api);
    expect(find.byKey(const Key('income-total')), findsNothing);
    api.paymentError = null;
    await t.tap(find.byType(FilledButton).last);
    await t.pumpAndSettle();
    expect(_total(t), ProKit.money(8000));
  });

  testWidgets('a returned payment stays listed with nothing left of it', (t) async {
    await _open(t, _api(status: PaymentStatus.refunded)..paymentData = OrderPayment(
      amountTenge: 8000,
      payment: Payment(status: PaymentStatus.refunded, amountTenge: 8000, refundedTenge: 8000, confirmedAt: CityTime.now()),
    ));
    expect(_total(t), ProKit.money(0));
    expect(find.byKey(const Key('income-done')), findsOneWidget);
    expect(find.textContaining('Деньги возвращены'), findsOneWidget);
  });

  testWidgets('earlier months open only when they have payments', (t) async {
    final now = CityTime.now();
    final api = _api()
      ..paymentData = OrderPayment(
        amountTenge: 8000,
        payment: Payment(status: PaymentStatus.succeeded, amountTenge: 8000, confirmedAt: DateTime(now.year, now.month - 1, 15)),
      );
    await _open(t, api);
    IconButton arrow(String key) => t.widget(find.byKey(Key(key)));
    expect(find.byKey(const Key('income-total')), findsNothing);
    expect(arrow('income-next').onPressed, isNull);
    await t.tap(find.byKey(const Key('income-prev')));
    await t.pumpAndSettle();
    expect(_total(t), ProKit.money(8000));
    expect(arrow('income-prev').onPressed, isNull);
    await t.tap(find.byKey(const Key('income-next')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('income-total')), findsNothing);
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final tab in ['home', 'orders', 'schedule', 'income', 'profile']) {
      testWidgets('capture V2 $tab ${mode.name}', (t) async {
        await captureScreen(
          t,
          '$tab-${mode.name}',
          _shell(_api()),
          logical: const Size(390, 844),
          mode: mode,
          statusInset: 34,
          settle: (t) async {
            await t.pumpAndSettle();
            await t.tap(find.byKey(Key('tab-$tab')));
            await t.pumpAndSettle();
          },
        );
      }, skip: !shotsEnabled);
    }
  }
}
