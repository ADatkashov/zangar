import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime, Feed, FeedItem, ZangarColors;
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/completed_job_screen.dart';
import 'package:zangar_pro/ui/job_screen.dart';
import 'package:zangar_pro/ui/notifications_screen.dart';
import 'package:zangar_pro/ui/pro_kit.dart';
import 'package:zangar_pro/ui/strings.dart';

import 'support/contrast.dart';
import 'support/fake_jobs.dart' as ui show FakeApi, job;

Map<String, dynamic> wire({
  String? status,
  bool canConfirm = true,
  bool payable = true,
  int? amount = 25000,
  String? method = 'cash',
  String mode = 'direct',
}) => {
  'mode': mode,
  'orderId': 'j1',
  'amountTenge': amount,
  'payable': payable,
  'canConfirm': canConfirm,
  'methods': ['kaspi_qr', 'cash'],
  'payment': status == null
      ? null
      : {
          'id': 'p1',
          'status': status,
          'mode': mode,
          'amountTenge': amount,
          'commissionTenge': 0,
          'method': method,
          'partnerName': 'ТОО Мастер',
        },
  'returns': <Object>[],
  'history': <Object>[],
};

OrderPayment pay({
  PaymentStatus? status,
  bool canConfirm = false,
  bool payable = true,
  int? amount = 25000,
  PaymentMethod? method = PaymentMethod.cash,
  String mode = 'direct',
  int refunded = 0,
  int openReturns = 0,
  String? rejection,
  String? confirmedBy,
}) => OrderPayment(
  mode: mode,
  amountTenge: amount,
  payable: payable,
  canConfirm: canConfirm,
  methods: const [PaymentMethod.kaspiQr, PaymentMethod.cash],
  payment: status == null
      ? null
      : Payment(
          status: status,
          mode: mode,
          amountTenge: amount ?? 0,
          method: method,
          partnerName: 'ТОО Мастер',
          refundedTenge: refunded,
          openReturns: openReturns,
          rejectionReason: rejection,
          confirmedByRole: confirmedBy,
          confirmedAt: confirmedBy == null ? null : DateTime(2026, 12, 14, 16, 5),
        ),
);

ui.FakeApi fake(OrderPayment data) =>
    ui.FakeApi([ui.job(JobStatus.completed, orderNumber: 'Z-10458')])..paymentData = data;

Future<void> pump(
  WidgetTester t,
  Widget home, {
  String lang = 'ru',
  bool dark = false,
  Size size = const Size(400, 800),
  double scale = 1,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: proLightTheme(),
      darkTheme: proDarkTheme(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: w!,
      ),
      home: home,
    ),
  );
}

Widget screen(ui.FakeApi api) => JobScreen(job: api.jobs.single, api: api);

Future<void> show(WidgetTester t, String key) async {
  // Above the viewport the widget is already built; scrolling down would never find it.
  if (find.byKey(Key(key), skipOffstage: false).evaluate().isEmpty) {
    await t.scrollUntilVisible(find.byKey(Key(key)), 120, scrollable: find.byType(Scrollable).first);
  }
  await t.ensureVisible(find.byKey(Key(key), skipOffstage: false));
  await t.pumpAndSettle();
}

/// The payment sits behind the report's «estimate and payment» row.
Future<void> openMoney(WidgetTester t) => tapKey(t, 'job-money');

Future<void> tapKey(WidgetTester t, String key) async {
  await show(t, key);
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

http.Response reply(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

HttpJobsApi httpApi(http.Response response, List<http.Request> log) => HttpJobsApi(
  baseUrl: 'https://hs.test',
  send: (build) async {
    log.add(build() as http.Request);
    return response;
  },
);

void main() {
  group('wire contract', () {
    test('GET /pro/jobs/{id}/payment', () async {
      final log = <http.Request>[];
      final p = await HttpJobPaymentApi(httpApi(reply(wire(status: 'processing')), log)).payment('j1');
      expect(log.single.method, 'GET');
      expect(log.single.url.path, '/api/v1/pro/jobs/j1/payment');
      expect(p.amountTenge, 25000);
      expect(p.canConfirm, isTrue);
      expect(p.methods, [PaymentMethod.kaspiQr, PaymentMethod.cash]);
      expect(p.payment!.status, PaymentStatus.processing);
      expect(p.payment!.method, PaymentMethod.cash);
      expect(p.confirmable, isTrue);
    });

    test('POST confirm sends exactly amountTenge and method', () async {
      final log = <http.Request>[];
      await HttpJobPaymentApi(httpApi(reply(wire(status: 'succeeded')), log))
          .confirmPayment('j1', amountTenge: 25000, method: PaymentMethod.cardPos);
      expect(log.single.method, 'POST');
      expect(log.single.url.path, '/api/v1/pro/jobs/j1/payment/confirm');
      expect(jsonDecode(log.single.body), {'amountTenge': 25000, 'method': 'card_pos'});
    });

    test('403 not_collector and 409 amount_mismatch are typed', () async {
      for (final (status, code) in [(403, 'not_collector'), (409, 'amount_mismatch')]) {
        final api = HttpJobPaymentApi(httpApi(reply({'code': code}, status), []));
        final e = await api
            .confirmPayment('j1', amountTenge: 1, method: PaymentMethod.cash)
            .then<Object>((_) => 'ok', onError: (Object e) => e) as JobsApiException;
        expect(e.notCollector, code == 'not_collector');
        expect(e.paymentAmountMismatch, code == 'amount_mismatch');
      }
    });

    test('nulls, unknown values and timestamps', () {
      final empty = OrderPayment.fromJson(wire(amount: null, payable: false));
      expect(empty.amountTenge, isNull);
      expect(empty.confirmable, isFalse);
      final p = Payment.fromJson({
        'status': 'something_new',
        'amountTenge': 10,
        'method': 'crypto',
        'confirmedAt': '2026-12-14T16:05:00+05:00',
      });
      expect(p.status, PaymentStatus.unknown);
      expect(p.method, PaymentMethod.other);
      expect(p.confirmedAt, DateTime(2026, 12, 14, 16, 5));
    });

    test('confirmable follows the server canConfirm', () {
      expect(pay(canConfirm: true).confirmable, isTrue);
      expect(pay().confirmable, isFalse);
      expect(pay(canConfirm: true, amount: null).confirmable, isFalse);
      expect(pay(canConfirm: true, status: PaymentStatus.succeeded).confirmable, isFalse);
      expect(pay(canConfirm: true, status: PaymentStatus.refunded).confirmable, isFalse);
      // A cancelled online attempt on a direct platform stays confirmable when the server says so.
      final afterOnline = OrderPayment.fromJson({
        ...wire(status: 'cancelled'),
        'payment': {'status': 'cancelled', 'mode': 'online', 'amountTenge': 25000},
      });
      expect(afterOnline.direct, isTrue);
      expect(afterOnline.confirmable, isTrue);
    });
  });

  group('payment block', () {
    final states = <String, (OrderPayment, String)>{
      'awaiting completion': (pay(payable: false), 'Ждём подтверждения работ'),
      'awaiting client': (pay(), 'Ожидает оплаты клиентом'),
      'awaiting confirmation': (pay(status: PaymentStatus.processing), 'Ожидает подтверждения'),
      'confirmed': (pay(status: PaymentStatus.succeeded, payable: false, confirmedBy: 'business'), 'Получение подтверждено'),
      'returned': (pay(status: PaymentStatus.refunded, payable: false, refunded: 25000), 'Деньги возвращены'),
      'partly returned': (pay(status: PaymentStatus.partiallyRefunded, payable: false, refunded: 5000), 'Часть суммы возвращена'),
    };
    for (final MapEntry(:key, :value) in states.entries) {
      testWidgets('state: $key, no action without the grant', (t) async {
        await pump(t, screen(fake(value.$1)));
        await t.pumpAndSettle();
        await openMoney(t);
        await show(t, 'payment-status');
        expect(find.text(value.$2), findsOneWidget);
        expect(find.text(ProKit.money(25000)), findsOneWidget);
        expect(find.byKey(const Key('payment-confirm-open')), findsNothing);
        expect(find.textContaining('омисси'), findsNothing);
      });
    }

    testWidgets('without the grant it says the company confirms', (t) async {
      await pump(t, screen(fake(pay(status: PaymentStatus.processing))));
      await t.pumpAndSettle();
      await openMoney(t);
      await show(t, 'payment-who-confirms');
      expect(find.textContaining('«ТОО Мастер»'), findsOneWidget);
      expect(find.text('Наличные'), findsOneWidget);
      expect(find.textContaining('не банковская проверка'), findsOneWidget);
    });

    testWidgets('confirmed by the business, not «verified»; rejection reason and open return', (t) async {
      await pump(t, screen(fake(pay(status: PaymentStatus.succeeded, confirmedBy: 'business', openReturns: 1))));
      await t.pumpAndSettle();
      await openMoney(t);
      await show(t, 'payment-return-open');
      expect(find.textContaining('Подтверждено компанией · 14 дек, 16:05'), findsOneWidget);

      await t.pumpWidget(const SizedBox());
      await pump(t, screen(fake(pay(status: PaymentStatus.created, rejection: 'нет поступления'))));
      await t.pumpAndSettle();
      await openMoney(t);
      await show(t, 'payment-status');
      expect(find.text('Подтверждение отклонено: нет поступления'), findsOneWidget);
    });

    testWidgets('no amount', (t) async {
      await pump(t, screen(fake(pay(amount: null, payable: false, canConfirm: true))));
      await t.pumpAndSettle();
      await openMoney(t);
      await show(t, 'payment-no-amount');
      expect(find.byKey(const Key('payment-confirm-open')), findsNothing);
    });

    testWidgets('a promo discount is named and the amount to collect is the discounted one', (t) async {
      final data = OrderPayment.fromJson({...wire(canConfirm: true, amount: 22500), 'discountTenge': 2500, 'promoCode': 'SALE10'});
      await pump(t, screen(fake(data)));
      await t.pumpAndSettle();
      await openMoney(t);
      await show(t, 'payment-discount');
      expect(find.text('Учтена скидка по промокоду SALE10: −${ProKit.money(2500)}'), findsOneWidget);
      expect(find.text(ProKit.money(22500)), findsOneWidget);
    });

    testWidgets('loading, error and retry', (t) async {
      final api = _Gated(pay())..paymentError = const JobsApiException(500, 'internal_error');
      await pump(t, screen(api));
      await t.pump();
      await t.tap(find.byKey(const Key('job-money')));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.scrollUntilVisible(find.byKey(const Key('payment-loading')), 120, scrollable: find.byType(Scrollable).first);
      api.gate0.complete();
      await t.pumpAndSettle();
      await show(t, 'payment-error');
      api.paymentError = null;
      await tapKey(t, 'payment-retry');
      await show(t, 'payment-status');
    });

    testWidgets('confirm step shows amount and method, then sends them once', (t) async {
      final api = fake(pay(status: PaymentStatus.processing, canConfirm: true));
      await pump(t, screen(api));
      await t.pumpAndSettle();
      await openMoney(t);
      await tapKey(t, 'payment-confirm-open');
      expect(find.byKey(const Key('payment-confirm-screen')), findsOneWidget);
      expect(find.text(ProKit.money(25000)), findsOneWidget);
      await tapKey(t, 'payment-confirm-next');
      expect(find.text(ProKit.money(25000)), findsOneWidget);
      expect(find.text('Наличные'), findsOneWidget);
      expect(api.calls.where((c) => c.startsWith('payment-confirm')), isEmpty);
      await t.tap(find.byKey(const Key('payment-confirm-submit')));
      await t.pumpAndSettle();
      expect(api.calls.where((c) => c.startsWith('payment-confirm')), ['payment-confirm:j1:25000:cash']);
      await show(t, 'payment-status');
      expect(find.text('Получение подтверждено'), findsOneWidget);
      expect(find.textContaining('Подтверждено специалистом'), findsOneWidget);
      expect(find.byKey(const Key('payment-confirm-open')), findsNothing);
    });

    testWidgets('no client choice: a method must be picked first; cancel sends nothing', (t) async {
      final api = fake(pay(canConfirm: true));
      await pump(t, screen(api));
      await t.pumpAndSettle();
      await openMoney(t);
      await tapKey(t, 'payment-confirm-open');
      final next = find.byKey(const Key('payment-confirm-next'));
      expect(t.widget<FilledButton>(next).onPressed, isNull);
      await tapKey(t, 'payment-method-kaspi_qr');
      expect(t.widget<FilledButton>(next).onPressed, isNotNull);
      await tapKey(t, 'payment-confirm-next');
      await tapKey(t, 'payment-confirm-cancel'); // back to the first step
      expect(find.byKey(const Key('payment-confirm-submit')), findsNothing);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(api.calls.where((c) => c.startsWith('payment-confirm')), isEmpty);
    });

    testWidgets('403 not_collector: refreshes, explains, drops the action', (t) async {
      final api = fake(pay(status: PaymentStatus.processing, canConfirm: true))
        ..paymentConfirmError = const JobsApiException(403, 'not_collector');
      await pump(t, screen(api));
      await t.pumpAndSettle();
      await openMoney(t);
      await tapKey(t, 'payment-confirm-open');
      await tapKey(t, 'payment-confirm-next');
      final reads = api.paymentReads; // the report row and the payment screen have read once each
      api.paymentData = pay(status: PaymentStatus.processing); // the grant was withdrawn
      await t.tap(find.byKey(const Key('payment-confirm-submit')));
      await t.pumpAndSettle();
      await show(t, 'payment-notice');
      expect(find.text(Strings('ru')['payNotCollector']), findsOneWidget);
      expect(find.byKey(const Key('payment-confirm-open')), findsNothing);
      expect(api.paymentReads, reads + 1);
    });

    testWidgets('409 amount_mismatch: refreshes to the new amount and asks again', (t) async {
      final api = fake(pay(status: PaymentStatus.processing, canConfirm: true))
        ..paymentConfirmError = const JobsApiException(409, 'amount_mismatch');
      await pump(t, screen(api));
      await t.pumpAndSettle();
      await openMoney(t);
      await tapKey(t, 'payment-confirm-open');
      await tapKey(t, 'payment-confirm-next');
      api.paymentData = pay(status: PaymentStatus.processing, canConfirm: true, amount: 27000);
      await t.tap(find.byKey(const Key('payment-confirm-submit')));
      await t.pumpAndSettle();
      await show(t, 'payment-notice');
      expect(find.text(Strings('ru')['payAmountChanged']), findsOneWidget);
      expect(find.text(ProKit.money(27000)), findsOneWidget);
      api.paymentConfirmError = null;
      await tapKey(t, 'payment-confirm-open');
      await tapKey(t, 'payment-confirm-next');
      await t.tap(find.byKey(const Key('payment-confirm-submit')));
      await t.pumpAndSettle();
      expect(api.calls.last, 'payment-confirm:j1:27000:cash');
    });

    testWidgets('right after completion the server amount is the total', (t) async {
      final api = fake(pay(payable: false, amount: 31000));
      await pump(
        t,
        CompletedJobScreen(
          job: api.jobs.single,
          api: api,
        ),
      );
      await t.pumpAndSettle();
      await show(t, 'payment-status');
      expect(find.text(ProKit.money(31000), skipOffstage: false), findsWidgets);
    });

    testWidgets('not shown before completion', (t) async {
      final api = ui.FakeApi([ui.job(JobStatus.inProgress)]);
      await pump(t, screen(api));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('job-money')), findsNothing);
      expect(find.byKey(const Key('job-payment'), skipOffstage: false), findsNothing);
      expect(api.paymentReads, 0);
    });

    for (final lang in ['ru', 'kk', 'en']) {
      for (final dark in [false, true]) {
        testWidgets('320dp at 200% text: $lang ${dark ? 'dark' : 'light'}', (t) async {
          final api = fake(pay(
            status: PaymentStatus.processing,
            canConfirm: true,
            amount: 12500000,
            method: PaymentMethod.cardPos,
            openReturns: 1,
          ));
          await pump(t, screen(api), lang: lang, dark: dark, size: const Size(320, 640), scale: 2);
          await t.pumpAndSettle();
          await openMoney(t);
          await tapKey(t, 'payment-confirm-open');
          await show(t, 'payment-method-cash');
          expect(t.takeException(), isNull);
          await tapKey(t, 'payment-confirm-next');
          await show(t, 'payment-confirm-warning');
          expect(t.takeException(), isNull);
          await tapKey(t, 'payment-confirm-cancel');
          await t.pumpWidget(const SizedBox());
          await pump(t, screen(fake(pay(status: PaymentStatus.processing))), lang: lang, dark: dark, size: const Size(320, 640), scale: 2);
          await t.pumpAndSettle();
          await openMoney(t);
          expect(t.takeException(), isNull);
        });
      }
    }

    test('warning text on the pending surface keeps AA contrast', () {
      for (final theme in [proLightTheme(), proDarkTheme()]) {
        final z = theme.extension<ZangarColors>()!;
        expect(contrast(z.pending.fg, z.pending.bg), greaterThanOrEqualTo(4.5));
      }
    });
  });

  group('booking events', () {
    for (final lang in ['ru', 'kk', 'en']) {
      test('labels in $lang', () {
        final s = Strings(lang);
        for (final a in paymentFeedActions) {
          final item = FeedItem(id: 1, bookingId: 'j1', serviceTitle: 'x', action: a, status: 'completed', at: DateTime(2026), read: false);
          final text = describeProFeedItem(item, (k) => s[k]);
          expect(text, s['ntf_$a']);
          expect(text, isNot(s['ntf_generic']));
          expect(text, isNot('ntf_$a'));
        }
      });
    }

    testWidgets('a payment event is listed with its label', (t) async {
      await pump(
        t,
        ProNotificationsScreen(
          load: () async => Feed(unread: 0, items: [
            FeedItem(id: 1, bookingId: 'j1', serviceTitle: 'x', action: 'payment_claimed', status: 'completed', at: CityTime.now(), read: true),
          ]),
          markRead: () async {},
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Клиент отметил оплату'), findsOneWidget);
    });
  });
}

/// Holds the first payment read until [gate0] completes (loading state).
class _Gated extends ui.FakeApi {
  _Gated(OrderPayment data) : super([ui.job(JobStatus.completed)]) {
    paymentData = data;
  }
  final gate0 = Completer<void>();

  @override
  Future<OrderPayment> payment(String jobId) async {
    await gate0.future;
    return super.payment(jobId);
  }
}
