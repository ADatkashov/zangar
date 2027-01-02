import 'job_steps.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/completed_job_screen.dart';
import 'package:zangar_pro/ui/estimate_detail_screen.dart';
import 'package:zangar_pro/ui/estimate_editor_screen.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/payment_confirm_screen.dart';

import 'fake_jobs.dart' as ui;
import 'pushed.dart';
import 'shot.dart';

/// V3.1 price, completion and money captures on the Figma frame size (390x844, sections 127:203034 and 127:203187).
const _frame = Size(390, 844);
const _title = 'Доп. работы по смесителю';

const _lines = [
  EstimateLine(kind: EstimateLineKind.service, title: 'Замена сифона', qty: 1, unit: 'шт', unitPriceTenge: 4000),
  EstimateLine(kind: EstimateLineKind.material, title: 'Труба 40 мм', qty: 2, unit: 'м', unitPriceTenge: 750),
  EstimateLine(kind: EstimateLineKind.service, title: 'Монтаж крана', qty: 1, unit: 'шт', unitPriceTenge: 4000),
];

Estimate _estimate(EstimateStatus status) =>
    Estimate(id: 'e1', kind: EstimateKind.estimate, title: _title, amountTenge: 9500, status: status, lines: _lines);

Job _job(JobStatus status) => ui.job(status, title: 'Замена смесителя', orderNumber: 'Z-100042', customerName: 'Алия Н.');

ui.FakeApi _api(EstimateStatus? estimate, {JobStatus status = JobStatus.inProgress}) {
  final api = ui.FakeApi([_job(status)]);
  if (estimate != null) api.estimates_.add(_estimate(estimate));
  api.report = const WorkReport(
    stages: [
      WorkStage(id: 's1', position: 1, title: 'Демонтаж старого сифона', status: StageStatus.done),
      WorkStage(id: 's2', position: 2, title: 'Установка трубы', status: StageStatus.done),
      WorkStage(id: 's3', position: 3, title: 'Проверка на протечки', status: StageStatus.done),
    ],
  );
  for (final (i, kind) in [PhotoKind.before, PhotoKind.before, PhotoKind.after].indexed) {
    api.photos_.add(JobPhoto(id: 'p$i', kind: kind, status: PhotoStatus.uploaded, sizeBytes: 1000));
  }
  return api;
}

void registerPriceCaptures() {
  testWidgets('capture v31 price screens', skip: !shotsEnabled, (t) async {
    Widget editor() => Pushed(EstimateEditorScreen(api: _api(null), jobId: 'j1', initialTitle: _title));
    Future<void> filled(WidgetTester t) async {
      await t.pumpAndSettle();
      await addEstimateLine(t, 'line-kind-service', 'Замена сифона', '4000');
      await addEstimateLine(t, 'line-kind-material', 'Труба 40 мм', '1500');
      await addEstimateLine(t, 'line-kind-service', 'Монтаж крана', '4000');
    }

    Future<void> tap(WidgetTester t, String key) async {
      await t.ensureVisible(find.byKey(Key(key)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(key)));
      await t.pumpAndSettle();
    }

    Future<void> shot(String name, Widget screen, [Future<void> Function(WidgetTester)? settle]) =>
        captureScreen(t, 'price_$name', screen, logical: _frame, settle: settle);

    await shot('editor', editor(), filled);
    await shot('line_add', editor(), (t) async {
      await t.pumpAndSettle();
      await tap(t, 'est-add-line');
      await tapLineKind(t, 'line-kind-material');
      await t.enterText(find.byKey(const Key('line-title')), 'Труба 40 мм');
      await t.enterText(find.byKey(const Key('line-qty')), '2');
      await t.enterText(find.byKey(const Key('line-price')), '750');
      await t.pumpAndSettle();
    });
    await shot('line_edit', editor(), (t) async {
      await filled(t);
      await tap(t, 'est-line-1');
    });
    await shot('preview', editor(), (t) async {
      await filled(t);
      await tap(t, 'est-preview');
    });
    for (final (name, status) in [
      ('waiting', EstimateStatus.proposed),
      ('approved', EstimateStatus.approved),
      ('rejected', EstimateStatus.rejected),
    ]) {
      await shot(
        name,
        EstimateDetailScreen(key: UniqueKey(), estimate: _estimate(status), job: _job(JobStatus.inProgress), onWithdraw: () async {}, onRevise: () {}),
      );
    }
    await shot(
      'withdraw_dialog',
      EstimateDetailScreen(key: UniqueKey(), estimate: _estimate(EstimateStatus.proposed), job: _job(JobStatus.inProgress), onWithdraw: () async {}),
      (t) async {
        await t.pumpAndSettle();
        await tap(t, 'estimate-detail-cancel');
      },
    );

    for (final (name, status) in [
      ('finish_review', EstimateStatus.approved),
      ('finish_pending', EstimateStatus.proposed),
      ('finish_none', null),
      ('finish_rejected', EstimateStatus.rejected),
    ]) {
      final api = _api(status);
      await shot(name, JobScreen(key: UniqueKey(), job: api.jobs.single, api: api), (t) async {
        await t.pumpAndSettle();
        await openCompletion(t);
      });
    }

    ui.FakeApi money(PaymentStatus? status, {bool confirm = false}) => _api(EstimateStatus.approved, status: JobStatus.completed)
      ..paymentData = OrderPayment(
        amountTenge: 9500,
        payable: status != null,
        canConfirm: confirm,
        methods: const [PaymentMethod.cash, PaymentMethod.kaspiQr, PaymentMethod.cardPos],
        payment: status == null ? null : Payment(status: status, amountTenge: 9500, method: PaymentMethod.kaspiQr),
      );
    for (final (name, api) in [('money_waiting', money(null)), ('money_collect_card', money(PaymentStatus.processing, confirm: true))]) {
      await shot(name, CompletedJobScreen(key: UniqueKey(), job: api.jobs.single, api: api));
    }
    Widget confirm() {
      final api = money(PaymentStatus.processing, confirm: true);
      return PaymentConfirmScreen(key: UniqueKey(), api: api, job: api.jobs.single, data: api.paymentData);
    }

    await shot('money_collect', confirm());
    await shot('money_confirm', confirm(), (t) async {
      await t.pumpAndSettle();
      await tap(t, 'payment-confirm-next');
    });
  });
}
