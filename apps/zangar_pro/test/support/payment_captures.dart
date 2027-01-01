import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/completed_job_screen.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/payment_confirm_screen.dart';

import 'capture_fixtures.dart';
import 'fake_jobs.dart' as ui show FakeApi;
import 'shot.dart';

const _awaiting = OrderPayment(
  amountTenge: 25000,
  payable: true,
  canConfirm: true,
  methods: [PaymentMethod.kaspiQr, PaymentMethod.cash, PaymentMethod.cardPos],
  payment: Payment(status: PaymentStatus.processing, amountTenge: 25000, method: PaymentMethod.kaspiQr, partnerName: 'Тестовая компания'),
);

final _confirmed = OrderPayment(
  amountTenge: 25000,
  payment: Payment(
    status: PaymentStatus.succeeded,
    amountTenge: 25000,
    method: PaymentMethod.cash,
    partnerName: 'Тестовая компания',
    confirmedByRole: 'business',
    confirmedAt: DateTime.utc(2026, 12, 8, 6, 40),
  ),
);

void registerPaymentCaptures() {
  testWidgets('capture direct payment states', skip: !shotsEnabled, (t) async {
    ui.FakeApi api(OrderPayment data) => tripApi()..paymentData = data;
    Job done(ui.FakeApi a) => a.jobs.firstWhere((j) => j.status == JobStatus.completed);

    Widget jobScreen(OrderPayment data) {
      final a = api(data);
      return JobScreen(key: UniqueKey(), job: done(a), api: a);
    }

    await trio(t, 'pay_job_confirmable', () => jobScreen(_awaiting));
    await trio(t, 'pay_job_confirmed', () => jobScreen(_confirmed));
    await trio(t, 'pay_confirm', () {
      final a = api(_awaiting);
      return PaymentConfirmScreen(key: UniqueKey(), api: a, job: done(a), data: _awaiting);
    });
    Widget completed() {
      final a = api(const OrderPayment(amountTenge: 25000));
      return CompletedJobScreen(key: UniqueKey(), api: a, job: done(a));
    }

    await trio(t, 'pay_completed', completed);

    // Scrolled states: what sits below the fold, including the narrow large-text layout.
    // On a job the payment sits one tap deeper, behind the «Смета и оплата» row.
    Future<void> Function(WidgetTester) scrolledTo(String key, {bool fromJob = false}) => (t) async {
      await t.pumpAndSettle();
      if (fromJob) {
        await t.scrollUntilVisible(find.byKey(const Key('job-money')), 120, scrollable: find.byType(Scrollable).first);
        await t.ensureVisible(find.byKey(const Key('job-money')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('job-money')));
        await t.pumpAndSettle();
      }
      await t.scrollUntilVisible(find.byKey(Key(key)), 120, scrollable: find.byType(Scrollable).last);
      await t.ensureVisible(find.byKey(Key(key)));
      await t.pumpAndSettle();
    };
    await captureScreen(t, 'pay_completed_scrolled', completed(), settle: scrolledTo('payment-refresh'));
    await captureScreen(t, 'pay_job_320_scrolled', jobScreen(_awaiting),
        logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'), settle: scrolledTo('payment-confirm-open', fromJob: true));
    final a = api(_awaiting);
    await captureScreen(t, 'pay_confirm_320_scrolled', PaymentConfirmScreen(key: UniqueKey(), api: a, job: done(a), data: _awaiting),
        logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'), settle: scrolledTo('payment-confirm-next'));
  });
}
