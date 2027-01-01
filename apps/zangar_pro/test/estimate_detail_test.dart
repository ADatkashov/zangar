import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/estimate_detail_screen.dart';
import 'package:zangar_pro/ui/pro_kit.dart';

import 'support/fake_jobs.dart';

Estimate _estimate(EstimateStatus status) => Estimate(
  id: 'e1',
  kind: EstimateKind.estimate,
  title: 'Замена смесителя',
  amountTenge: 36900,
  status: status,
  lines: const [
    EstimateLine(
      kind: EstimateLineKind.service,
      title: 'Замена смесителя',
      qty: 1,
      unit: 'усл.',
      unitPriceTenge: 12000,
    ),
    EstimateLine(
      kind: EstimateLineKind.material,
      title: 'Смеситель для кухни',
      qty: 1,
      unit: 'шт',
      unitPriceTenge: 24900,
    ),
  ],
);

Future<void> _open(
  WidgetTester t,
  Estimate e, {
  Future<void> Function()? onWithdraw,
}) async {
  t.view.physicalSize = const Size(800, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: proLightTheme(),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: EstimateDetailScreen(
        estimate: e,
        job: job(JobStatus.accepted),
        onWithdraw: onWithdraw,
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('estimate detail itemises works and materials with totals', (
    t,
  ) async {
    await _open(t, _estimate(EstimateStatus.approved));
    expect(find.text('Состав сметы'), findsOneWidget);
    expect(find.text('Позиций: 2'), findsOneWidget);
    expect(find.text('Работы'), findsOneWidget);
    expect(find.text('Материалы'), findsOneWidget);
    expect(find.text(ProKit.money(12000)), findsOneWidget);
    expect(find.text(ProKit.money(24900)), findsOneWidget);
    await t.tap(find.byKey(const Key('estimate-detail-items')));
    await t.pumpAndSettle();
    expect(find.text('Смеситель для кухни'), findsOneWidget);
    expect(find.text('1 шт × ${ProKit.money(24900)}'), findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('estimate-detail-total')));
    expect(find.byKey(const Key('estimate-detail-total')), findsOneWidget);
    expect(find.text(ProKit.money(36900)), findsWidgets);
    expect(find.byKey(const Key('estimate-detail-cancel')), findsNothing);
  });

  testWidgets('pending estimate can be cancelled and closes the screen', (
    t,
  ) async {
    var withdrawn = false;
    await _open(
      t,
      _estimate(EstimateStatus.proposed),
      onWithdraw: () async => withdrawn = true,
    );
    await t.scrollUntilVisible(
      find.byKey(const Key('estimate-detail-cancel')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.byKey(const Key('estimate-detail-cancel')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('withdraw-back')));
    await t.pumpAndSettle();
    expect(withdrawn, isFalse, reason: 'Back in the question withdraws nothing');
    await t.tap(find.byKey(const Key('estimate-detail-cancel')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('withdraw-confirm')));
    await t.pumpAndSettle();
    expect(withdrawn, isTrue);
    expect(find.byKey(const Key('estimate-detail')), findsNothing);
  });

  testWidgets('estimate detail lays out at 320 dp, 200 % text, dark', (t) async {
    t.view.physicalSize = const Size(640, 1280);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    for (final dark in [false, true]) {
      await t.pumpWidget(
        MaterialApp(
          theme: dark ? proDarkTheme() : proLightTheme(),
          supportedLocales: const [Locale('ru')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (c, w) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(2)),
            child: w!,
          ),
          home: EstimateDetailScreen(
            estimate: _estimate(EstimateStatus.rejected),
            job: job(JobStatus.accepted),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('Смета'), findsWidgets);
    }
  });
}
