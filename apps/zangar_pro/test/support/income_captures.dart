import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/pro_shell.dart';
import 'package:zangar_pro/ui/reviews_screen.dart';

import 'fake_jobs.dart';
import 'shot.dart';

/// Captures of income, rating and reviews against the Figma V3.1 frames (390x844).
const _size = Size(390, 844);

/// Answers each order with its own payment.
class _Api extends FakeApi {
  _Api(super.jobs, this.payments);
  final Map<String, OrderPayment> payments;

  @override
  Future<OrderPayment> payment(String jobId) async => payments[jobId] ?? const OrderPayment();
}

/// [count] completed orders, the latest first; the first ones carry the frame's payments.
_Api _incomeApi({int count = 4}) {
  final now = CityTime.now();
  final rows = <(String, int, PaymentMethod, PaymentStatus)>[
    ('Чистка кондиционера', 12000, PaymentMethod.kaspiQr, PaymentStatus.succeeded),
    ('Замена смесителя', 8000, PaymentMethod.cash, PaymentStatus.succeeded),
    ('Ремонт розетки', 6500, PaymentMethod.cardPos, PaymentStatus.succeeded),
    ('Сборка шкафа', 5000, PaymentMethod.cash, PaymentStatus.refunded),
  ];
  final jobs = <Job>[];
  final payments = <String, OrderPayment>{};
  for (var i = 0; i < count; i++) {
    final at = DateTime(now.year, now.month, now.day - i, 10);
    final row = rows[i % rows.length];
    jobs.add(job(JobStatus.completed, id: 'c$i', title: row.$1, slot: at));
    if (i >= rows.length) continue;
    payments['c$i'] = OrderPayment(
      amountTenge: row.$2,
      payment: Payment(
        status: row.$4,
        amountTenge: row.$2,
        refundedTenge: row.$4 == PaymentStatus.refunded ? row.$2 : 0,
        method: row.$3,
        confirmedAt: at,
      ),
    );
  }
  return _Api(jobs, payments);
}

FakeApi _reviewsApi() => FakeApi([])
  ..meData = const ProMe(
    name: 'Ерлан',
    partnerName: 'Компания',
    available: true,
    ratingAvg: 4.9,
    publishedReviews: 2,
    totalReviews: 3,
    completedJobs: 40,
  )
  ..reviewsData.addAll([
    ProReview(
      id: 'r1',
      bookingId: 'b1',
      orderNumber: 'Z-100031',
      serviceTitle: 'Ремонт розетки',
      rating: 5,
      comment: 'Быстро и аккуратно, всё объяснил',
      punctual: true,
      quality: true,
      tidy: true,
      published: true,
      createdAt: DateTime(2026, 12, 28, 12),
    ),
    ProReview(
      id: 'r2',
      bookingId: 'b2',
      orderNumber: 'Z-100024',
      serviceTitle: 'Прочистка засора',
      rating: 4,
      comment: 'Опоздал на 10 минут',
      punctual: false,
      published: true,
      createdAt: DateTime(2026, 12, 21, 12),
    ),
    ProReview(
      id: 'r3',
      bookingId: 'b3',
      orderNumber: 'Z-100019',
      serviceTitle: 'Установка розетки',
      rating: 5,
      published: false,
      createdAt: DateTime(2026, 12, 19, 12),
    ),
  ]);

typedef _Variant = (String, ThemeMode, Locale, Size, double);

const _variants = <_Variant>[
  ('', ThemeMode.light, Locale('ru'), _size, 1),
  ('-dark', ThemeMode.dark, Locale('ru'), _size, 1),
  ('-kk', ThemeMode.light, Locale('kk'), _size, 1),
  ('-en', ThemeMode.light, Locale('en'), _size, 1),
  ('-small', ThemeMode.light, Locale('ru'), Size(320, 568), 1),
  ('-200', ThemeMode.light, Locale('ru'), _size, 2),
];

Future<void> _tap(WidgetTester t, List<String> keys) async {
  await t.pumpAndSettle();
  for (final key in keys) {
    final target = find.byKey(Key(key));
    if (target.evaluate().isEmpty) return;
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }
}

void registerIncomeCaptures() {
  Widget shell(FakeApi api) => ProShell(api: api, settings: AppSettings(), onSignOut: () {});
  final screens = <String, (Widget Function(), List<String>)>{
    'income-month': (() => shell(_incomeApi()), ['tab-income']),
    'income-empty': (() => shell(_incomeApi(count: 0)), ['tab-income']),
    'income-limited': (() => shell(_incomeApi(count: 41)), ['tab-income']),
    'reviews': (() => ReviewsScreen(api: _reviewsApi()), const []),
    'reviews-empty': (() => ReviewsScreen(api: FakeApi([])), const []),
    'review-detail': (() => ReviewsScreen(api: _reviewsApi()), ['review-r1']),
    'rating': (() => ReviewsScreen(api: _reviewsApi()), ['my-rating']),
  };
  for (final MapEntry(key: name, value: (build, taps)) in screens.entries) {
    testWidgets('capture v31 $name', skip: !shotsEnabled, (t) async {
      for (final (suffix, mode, locale, size, scale) in _variants) {
        await t.pumpWidget(const SizedBox());
        await captureScreen(
          t,
          '$name$suffix',
          build(),
          logical: size,
          mode: mode,
          locale: locale,
          textScale: scale,
          statusInset: 44,
          settle: (t) => _tap(t, taps),
        );
      }
    });
  }
}
