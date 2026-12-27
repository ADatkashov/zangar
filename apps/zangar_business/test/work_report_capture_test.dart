import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/orders/work_report.dart';
import 'package:zangar_business/ui/estimate_detail_screen.dart';
import 'package:zangar_business/ui/estimate_edit_screen.dart';
import 'package:zangar_business/ui/order_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_fixtures.dart' show FakeApi;
import 'support/shot.dart';
import 'work_report_test.dart' show WorkFake;

/// Opt-in design captures of refs 24/25 (blocks added by `V65__order_stages`); no-op without the ZANGAR_SHOTS env vars.
void main() {
  final slot = CityTime.now().copyWith(hour: 15, minute: 0, second: 0, millisecond: 0, microsecond: 0);
  Order inProgress() => Order(
    id: 'o24', status: OrderStatus.inProgress, serviceTitle: 'Замена смесителя', slot: slot, slotMinutes: 120, street: 'Алматы, ул. Абая, 150', apartment: '32',
    version: 3, serviceId: 's1', specialistId: 'sp1', specialistName: 'Ерлан К.', orderNumber: 'HS-45829', priceType: 'fixed', priceFrom: 18000, currency: 'KZT',
  );
  final est = OrderEstimate(
    id: 'e25', extra: false, title: 'Замена смесителя', amountTenge: 18000, status: EstimateStatus.proposed, createdAt: slot.copyWith(hour: 14, minute: 32),
    lines: const [
      EstimateLine(id: 'l1', kind: 'service', title: 'Замена смесителя', qty: 1, unit: 'усл', unitPriceTenge: 12000, lineTotalTenge: 12000, position: 0),
      EstimateLine(id: 'l2', kind: 'material', title: 'Смеситель', qty: 1, unit: 'шт', unitPriceTenge: 6000, lineTotalTenge: 6000, position: 1),
    ],
  );

  Future<void> scrollTo(WidgetTester t, String key, [double dy = -380]) async {
    await t.pumpAndSettle();
    await t.drag(find.byType(Scrollable).first, Offset(0, dy));
    await t.pumpAndSettle();
  }

  FakeApi base() => FakeApi([inProgress()])
    ..eventData = [
      OrderEvent(action: 'create', toStatus: 'pending', actorRole: 'consumer', at: slot.copyWith(hour: 14, minute: 20)),
      OrderEvent(action: 'confirm', fromStatus: 'pending', toStatus: 'confirmed', actorRole: 'business', at: slot.copyWith(hour: 14, minute: 32)),
      OrderEvent(action: 'assign', fromStatus: 'confirmed', toStatus: 'assigned', actorRole: 'business', at: slot.copyWith(hour: 14, minute: 36)),
    ]
    ..photoList = [OrderPhoto(id: 'p1', kind: 'before', sizeBytes: 2048), OrderPhoto(id: 'p2', kind: 'after', sizeBytes: 4096)]
    ..estimateData = [est];

  WorkFake work() => WorkFake([inProgress()])
    ..eventData = base().eventData
    ..photoList = base().photoList
    ..estimateData = [est]
    ..stages = [
      WorkStage(id: 's1', position: 1, title: 'Выезд на адрес', status: StageStatus.done, doneAt: slot),
      WorkStage(id: 's2', position: 2, title: 'Диагностика', status: StageStatus.done, doneAt: slot.copyWith(minute: 20)),
      const WorkStage(id: 's3', position: 3, title: 'Выполнение работ', status: StageStatus.inProgress),
      const WorkStage(id: 's4', position: 4, title: 'Завершение и фотоотчёт', status: StageStatus.pending),
    ]
    ..note = const MasterNote(comment: 'Замена смесителя, проверка герметичности.', byBusiness: false);

  testWidgets('capture ref24 before (no report contract)', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ref24_before', OrderScreen(order: inProgress(), api: base()), logical: const Size(400, 800), settle: (t) => scrollTo(t, 'x', -260));
  });

  for (final dark in [false, true]) {
    testWidgets('capture ref24 after dark=$dark', skip: !shotsEnabled, (t) async {
      final suffix = dark ? '_dark' : '';
      await captureScreen(t, 'ref24_after_top$suffix', OrderScreen(order: inProgress(), api: work()), logical: const Size(400, 800), mode: dark ? ThemeMode.dark : ThemeMode.light, settle: (t) => scrollTo(t, 'x', -260));
      await captureScreen(t, 'ref24_after_blocks$suffix', OrderScreen(order: inProgress(), api: work()), logical: const Size(400, 800), mode: dark ? ThemeMode.dark : ThemeMode.light, settle: (t) => scrollTo(t, 'x', -520));
      await captureScreen(t, 'ref24_after_comment$suffix', OrderScreen(order: inProgress(), api: work()), logical: const Size(400, 800), mode: dark ? ThemeMode.dark : ThemeMode.light, settle: (t) => scrollTo(t, 'x', -900));
    });
  }

  testWidgets('capture ref25 before and after', skip: !shotsEnabled, (t) async {
    await captureScreen(t, 'ref25_before', EstimateDetailScreen(api: base(), order: Order(id: 'o24', status: OrderStatus.completed, serviceTitle: 'Замена смесителя', slot: slot, slotMinutes: 120, street: 'Алматы, ул. Абая, 150', apartment: '32', version: 3, serviceId: 's1', specialistId: 'sp1', orderNumber: 'HS-45829', priceType: 'fixed', priceFrom: 18000, currency: 'KZT'), estimate: est), logical: const Size(400, 800));
    await captureScreen(t, 'ref25_after', EstimateDetailScreen(api: work(), order: inProgress(), estimate: est), logical: const Size(400, 800));
    await captureScreen(t, 'ref25_after_bottom', EstimateDetailScreen(api: work(), order: inProgress(), estimate: est), logical: const Size(400, 800), settle: (t) => scrollTo(t, 'x', -900));
    await captureScreen(t, 'ref25_edit', EstimateEditScreen(api: work(), order: inProgress(), estimate: est), logical: const Size(400, 800));
    await captureScreen(t, 'ref25_edit_dark_kk', EstimateEditScreen(api: work(), order: inProgress(), estimate: est), logical: const Size(400, 800), mode: ThemeMode.dark, locale: const Locale('kk'));
  });
}
