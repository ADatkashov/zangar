import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/services/services_api.dart';
import 'package:zangar_business/ui/employee_reviews_screen.dart';
import 'package:zangar_business/ui/employee_screen.dart';
import 'package:zangar_business/ui/service_categories_screen.dart';
import 'package:zangar_business/ui/today_screen.dart';
import 'package:zangar_design/zangar_design.dart';

import 'service_fixtures.dart' show FakeServices;
import 'order_fixtures.dart' show FakeApi, erlan;

Order job(OrderStatus status, {required String id, required DateTime slot, String? specialist, String number = '', bool urgent = false, int? priceFrom, String? priceType, String title = 'Электрик'}) => Order(
      id: id,
      status: status,
      serviceTitle: title,
      slot: slot,
      street: 'Абая 10',
      apartment: '25',
      version: 1,
      specialistId: specialist,
      specialistName: specialist == null ? null : 'Ерлан',
      serviceId: 'svc1',
      orderNumber: number,
      urgent: urgent,
      priceFrom: priceFrom,
      priceType: priceType,
    );

OfferService categoryOffer({required String id, String? category}) => OfferService(
      id: id,
      title: 'Электрик',
      summary: 'На дом',
      priceFrom: 8000,
      masterName: 'Ерлан',
      included: const ['Выезд'],
      workStart: '09:00',
      workEnd: '13:00',
      slotMinutes: 60,
      active: true,
      categoryId: category,
    );

/// Records the category the form sends, so the prefill from the category list is proven end-to-end.
class CategoryAwareServices extends FakeServices {
  CategoryAwareServices(super.items);
  final created = <String?>[];
  @override
  Future<OfferService> create(OfferInput input) {
    created.add(input.categoryId);
    return super.create(input);
  }
}

Future<void> pumpScreen(WidgetTester t, Widget child, {Size size = const Size(400, 900), double textScale = 1, String lang = 'ru', Brightness brightness = Brightness.light}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
  t.platformDispatcher.localesTestValue = [Locale(lang)];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: zangarLightTheme(),
    darkTheme: zangarDarkTheme(),
    supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    localeResolutionCallback: (l, supported) => supported.firstWhere((s) => s.languageCode == l?.languageCode, orElse: () => const Locale('ru')),
    home: child,
  ));
  await t.pumpAndSettle();
}

void main() {
  final today = DateTime(2026, 12, 8, 12);

  testWidgets('today: real counters, completion rate and the orders that need a decision', (t) async {
    final api = FakeApi([
      job(OrderStatus.pending, id: 'new', slot: DateTime(2026, 12, 8, 10), number: 'Z-100001', urgent: true),
      job(OrderStatus.confirmed, id: 'unassigned', slot: DateTime(2026, 12, 8, 11)),
      job(OrderStatus.confirmed, id: 'assigned', slot: DateTime(2026, 12, 8, 12), specialist: 'sp1'),
      job(OrderStatus.completed, id: 'done', slot: DateTime(2026, 12, 8, 13), specialist: 'sp1'),
      job(OrderStatus.cancelled, id: 'gone', slot: DateTime(2026, 12, 8, 14)),
      job(OrderStatus.pending, id: 'tomorrow', slot: DateTime(2026, 12, 9, 10)),
    ]);
    await pumpScreen(t, TodayScreen(api: api, now: today));

    expect(find.text('8 дек, вт'), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('today-orders-count'))).data, '5');
    expect(t.widget<Text>(find.byKey(const Key('today-completion'))).data, '20%');
    expect(find.descendant(of: find.byKey(const Key('today-in-work')), matching: find.text('2')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('today-waiting')), matching: find.text('1')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('today-completed')), matching: find.text('1')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('today-cancelled')), matching: find.text('1')), findsOneWidget);
    // Only the unconfirmed request and the confirmed one without a specialist need a decision; tomorrow is not today.
    expect(find.byKey(const Key('today-attention-new')), findsOneWidget);
    expect(find.text('Требуют внимания (2)'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('today-attention-unassigned')), 200);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('today-attention-unassigned')), findsOneWidget);
    expect(find.byKey(const Key('today-attention-assigned')), findsNothing);
    expect(find.byKey(const Key('today-attention-tomorrow')), findsNothing);

    await t.tap(find.byKey(const Key('today-attention-unassigned')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('action-assign')), findsOneWidget);
  });

  testWidgets('today: an attention row names the service category when the catalog has it', (t) async {
    final api = FakeApi([
      Order(id: 'n', orderNumber: 'Z-1', status: OrderStatus.pending, serviceId: 's1', serviceTitle: 'Замена розетки', slot: DateTime(2026, 12, 8, 10), street: '-', apartment: '-', version: 1),
    ]);
    final services = FakeServices(const [
      OfferService(id: 's1', title: 'Замена розетки', summary: '', priceFrom: 1, masterName: '', included: [], workStart: '09:00', workEnd: '18:00', slotMinutes: 60, active: true, categoryId: 'c1'),
    ]);
    await pumpScreen(t, TodayScreen(api: api, services: services, now: today));
    await t.scrollUntilVisible(find.byKey(const Key('today-attention-n')), 200);
    expect(find.text('Электрика · Замена розетки'), findsOneWidget);
  });

  testWidgets('today: an empty day is explicit and a failed load retries', (t) async {
    final api = FakeApi([])..listError = const OrdersApiException(502, 'http_502');
    await pumpScreen(t, TodayScreen(api: api, now: today));
    expect(find.byKey(const Key('today-error')), findsOneWidget);
    api.listError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('today-empty')), findsOneWidget);
  });

  testWidgets('employee: profile, the specialist orders with real tab counts, and deactivate/activate through the server', (t) async {
    final api = FakeApi([
      job(OrderStatus.confirmed, id: 'active', slot: DateTime(2026, 12, 8, 10), specialist: 'sp1', number: 'Z-100002', priceFrom: 35000, priceType: 'fixed'),
      job(OrderStatus.completed, id: 'done', slot: DateTime(2026, 12, 7, 10), specialist: 'sp1'),
      job(OrderStatus.pending, id: 'other', slot: DateTime(2026, 12, 8, 11), specialist: 'sp2'),
    ]);
    api.statsData = const SpecialistStats(specialistId: 'sp1', completedOrders: 9, activeOrders: 1, publishedReviews: 12, ratingAvg: 4.9);
    await pumpScreen(t, EmployeeScreen(api: api, specialist: erlan));

    expect(find.byKey(const Key('employee-name')), findsOneWidget);
    expect(find.text('Ерлан'), findsOneWidget);
    expect(find.text('Аккаунт привязан'), findsOneWidget);

    // The «Заказы» tab lists this employee's orders inline.
    await t.tap(find.byKey(const Key('employee-tab-orders')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-order-active')), findsOneWidget);
    expect(find.byKey(const Key('employee-order-other')), findsNothing);
    await t.tap(find.byKey(const Key('employee-tab-info')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('employee-stats-open')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-stats-open')));
    await t.pumpAndSettle();
    for (final label in ['Все (2)', 'Активные (1)', 'Завершённые (1)', 'Отменённые (0)']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byKey(const Key('employee-order-active')), findsOneWidget);
    expect(find.byKey(const Key('employee-order-other')), findsNothing);
    // ref-54 identity card + priced card: real count (2 own orders), published rating, grouped price
    expect(find.text('Активен'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('4,9'), findsOneWidget);
    expect(find.byKey(const Key('employee-order-price-active')), findsOneWidget);
    final priceData = (t.widget(find.byKey(const Key('employee-order-price-active'))) as Text).data!;
    expect(priceData.replaceAll(' ', ' '), '35 000 ₸'); // formatPrice groups with a non-breaking space
    await t.ensureVisible(find.byKey(const Key('employee-orders-tab-completed')));
    await t.tap(find.byKey(const Key('employee-orders-tab-completed')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-order-done')), findsOneWidget);
    expect(find.byKey(const Key('employee-order-active')), findsNothing);

    await t.tap(find.byWidgetPredicate((w) => w is BackButton || w.key == const Key('biz-back')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-tab-actions')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('employee-toggle')), 100);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-toggle')));
    await t.pumpAndSettle();
    expect(find.text('Деактивировать сотрудника?'), findsOneWidget);
    await t.tap(find.byKey(const Key('employee-toggle-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('updateSpecialist:sp1:Ерлан:false:true'));
    await t.drag(find.byType(ListView), const Offset(0, 3000));
    await t.pumpAndSettle();
    expect(find.text('Не работает'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Активировать сотрудника'), 100);
    await t.pumpAndSettle();
    expect(find.text('Активировать сотрудника'), findsOneWidget);

    ScaffoldMessenger.of(t.element(find.byKey(const Key('employee-toggle')))).hideCurrentSnackBar();
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const Key('employee-toggle')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-toggle')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-toggle-confirm')));
    await t.pumpAndSettle();
    expect(api.calls, contains('updateSpecialist:sp1:Ерлан:true:true'));
    expect(find.text('Не работает'), findsNothing);
  });

  testWidgets('employee reviews: star breakdown and service filter come from the returned reviews only', (t) async {
    OrderReview review(int rating, DateTime at, [String comment = '']) => OrderReview(rating: rating, comment: comment, createdAt: at);
    final api = FakeApi([
      job(OrderStatus.completed, id: 'r1', slot: DateTime(2026, 12, 8, 10), specialist: 'sp1', title: 'Сантехник'),
      job(OrderStatus.completed, id: 'r2', slot: DateTime(2026, 12, 8, 11), specialist: 'sp1', title: 'Сантехник'),
      job(OrderStatus.completed, id: 'r3', slot: DateTime(2026, 12, 8, 12), specialist: 'sp1', title: 'Электрик'),
      job(OrderStatus.completed, id: 'r4', slot: DateTime(2026, 12, 8, 13), specialist: 'sp1', title: 'Электрик'),
      job(OrderStatus.completed, id: 'other', slot: DateTime(2026, 12, 8, 14), specialist: 'sp2'),
      job(OrderStatus.inProgress, id: 'live', slot: DateTime(2026, 12, 8, 15), specialist: 'sp1'),
    ]);
    api.feedbackById.addAll({
      'r1': OrderFeedback(review: review(5, DateTime(2026, 12, 10, 12), 'Отлично')),
      'r2': OrderFeedback(review: review(5, DateTime(2026, 12, 11, 12))),
      'r3': OrderFeedback(review: review(4, DateTime(2026, 12, 12, 12), 'Хорошо')),
      'r4': OrderFeedback(review: review(2, DateTime(2026, 12, 13, 12))),
      'other': OrderFeedback(review: review(1, DateTime(2026, 12, 13, 12))),
      'live': OrderFeedback(review: review(5, DateTime(2026, 12, 13, 12))),
    });
    await pumpScreen(t, EmployeeReviewsScreen(api: api, specialist: erlan));
    expect(find.byKey(const Key('employee-reviews-average')), findsOneWidget);
    expect(find.text('4,0'), findsWidgets); // breakdown + identity pill
    expect(find.text('Все отзывы (4)'), findsOneWidget);
    expect(find.text('4 отзыва'), findsOneWidget);
    expect((t.widget(find.byKey(const Key('employee-reviews-pct-5'))) as Text).data, '50%');
    expect((t.widget(find.byKey(const Key('employee-reviews-pct-4'))) as Text).data, '25%');
    expect((t.widget(find.byKey(const Key('employee-reviews-pct-3'))) as Text).data, '0%');
    expect((t.widget(find.byKey(const Key('employee-reviews-pct-2'))) as Text).data, '25%');
    expect((t.widget(find.byKey(const Key('employee-reviews-pct-1'))) as Text).data, '0%');
    for (final id in ['r1', 'r2', 'r3', 'r4']) {
      expect(find.byKey(Key('employee-review-$id')), findsOneWidget);
    }
    expect(find.byKey(const Key('employee-review-other')), findsNothing);
    expect(find.byKey(const Key('employee-review-live')), findsNothing);
    expect(find.text('Отлично'), findsOneWidget);

    await t.tap(find.byKey(const Key('employee-reviews-service-filter')));
    await t.pumpAndSettle();
    expect(find.text('Все услуги'), findsOneWidget);
    await t.tap(find.text('Электрик').last);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-review-r1')), findsNothing);
    expect(find.byKey(const Key('employee-review-r3')), findsOneWidget);
    expect(find.byKey(const Key('employee-review-r4')), findsOneWidget);
    expect(find.text('3,0'), findsWidgets);
    expect((t.widget(find.byKey(const Key('employee-reviews-pct-4'))) as Text).data, '50%');
  });

  testWidgets('employee: profile fields from the server render in the header', (t) async {
    final api = FakeApi([]);
    const specialist = Specialist(
      id: 'sp1',
      name: 'Ерлан',
      linked: true,
      active: true,
      phone: '+77015550000',
      specialtyRu: 'Сантехник',
      specialtyKk: 'Сантехник',
      specialtyEn: 'Plumber',
      experienceYears: 7,
    );
    await pumpScreen(t, EmployeeScreen(api: api, specialist: specialist));
    expect(find.byKey(const Key('employee-phone')), findsOneWidget);
    expect(find.text('+77015550000'), findsOneWidget);
    expect(find.byKey(const Key('employee-specialty')), findsOneWidget);
    expect(find.text('Сантехник'), findsOneWidget);
    expect(find.byKey(const Key('employee-experience')), findsOneWidget);
    expect(find.textContaining('7'), findsWidgets);
  });

  testWidgets('employee: a live-jobs refusal is explained and the profile keeps the server state', (t) async {
    final api = FakeApi([], team: [erlan])..updateError = const OrdersApiException(409, 'has_live_jobs');
    await pumpScreen(t, EmployeeScreen(api: api, specialist: erlan));
    await t.tap(find.byKey(const Key('employee-tab-actions')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('employee-toggle')), 100);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-toggle')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('employee-toggle-confirm')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('employee-error')), 100);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('employee-error')), findsOneWidget);
    expect(find.textContaining('текущие заказы'), findsOneWidget);
    expect(find.text('Не работает'), findsNothing);
  });

  testWidgets('categories: the real offers grouped by the server categories, search and add inside a category', (t) async {
    final api = CategoryAwareServices([
      categoryOffer(id: 'o1', category: 'c1'),
      categoryOffer(id: 'o2', category: 'c1'),
      categoryOffer(id: 'o3'),
    ]);
    await pumpScreen(t, ServiceCategoriesScreen(api: api));

    expect(find.byKey(const Key('category-c1')), findsOneWidget);
    expect(find.byKey(const Key('category-none')), findsOneWidget);
    expect(find.text('2 услуги'), findsOneWidget);
    expect(find.text('1 услуга'), findsOneWidget);

    await t.enterText(find.byKey(const Key('category-search')), 'электр');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('category-c1')), findsOneWidget);
    expect(find.byKey(const Key('category-none')), findsNothing);
    await t.tap(find.byKey(const Key('category-c1')));
    await t.pumpAndSettle();

    expect(t.widget<Text>(find.byKey(const Key('category-title'))).data, 'Электрика');
    expect(find.byKey(const Key('category-service-o1')), findsOneWidget);
    expect(find.byKey(const Key('category-service-o2')), findsOneWidget);

    await t.tap(find.byKey(const Key('category-add-service')));
    await t.pumpAndSettle();
    // The category of the list is preselected: step 1 passes straight through.
    Future<void> next() async {
      await t.ensureVisible(find.byKey(const Key('wiz-next')));
      await t.tap(find.byKey(const Key('wiz-next')));
      await t.pumpAndSettle();
    }

    await next();
    await t.enterText(find.byKey(const Key('svc-title')), 'Розетки');
    await t.enterText(find.byKey(const Key('svc-summary')), 'Замена розетки');
    await t.enterText(find.byKey(const Key('svc-master')), 'Айдос');
    await next();
    await t.enterText(find.byKey(const Key('svc-price')), '7000');
    await next();
    await next();
    await t.ensureVisible(find.byKey(const Key('svc-publish')));
    await t.tap(find.byKey(const Key('svc-publish')));
    await t.pumpAndSettle();
    expect(api.created, ['c1']); // the category of the list is prefilled into the form
    // Ref 39 applies to the category flow too: confirm publication, then land back on the category list.
    expect(find.byKey(const Key('svc-published')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('svc-published-done')), 300, scrollable: find.descendant(of: find.byKey(const Key('svc-published')), matching: find.byType(Scrollable))); // the larger ref-39 title pushes the exits below the fold
    await t.tap(find.byKey(const Key('svc-published-done')));
    await t.pumpAndSettle();
    expect(find.text('Розетки'), findsOneWidget);
  });

  testWidgets('categories: a failed load offers a retry, then the rows appear', (t) async {
    final api = CategoryAwareServices([categoryOffer(id: 'o1', category: 'c1')])..listError = const ServicesApiException(502, 'http_502');
    await pumpScreen(t, ServiceCategoriesScreen(api: api));
    expect(find.byKey(const Key('categories-error')), findsOneWidget);
    api.listError = null;
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('category-c1')), findsOneWidget);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('$lang, dark, 320dp at 200% text: no overflow on today, employee and categories', (t) async {
      final orders = FakeApi([
        job(OrderStatus.pending, id: 'new', slot: DateTime(2026, 12, 8, 10), number: 'Z-100001', urgent: true),
        job(OrderStatus.confirmed, id: 'assigned', slot: DateTime(2026, 12, 8, 12), specialist: 'sp1'),
      ]);
      await pumpScreen(t, TodayScreen(api: orders, now: today), size: const Size(320, 568), textScale: 2, lang: lang, brightness: Brightness.dark);
      expect(t.takeException(), isNull);

      await pumpScreen(t, EmployeeScreen(api: orders, specialist: erlan), size: const Size(320, 568), textScale: 2, lang: lang, brightness: Brightness.dark);
      expect(t.takeException(), isNull);

      final services = CategoryAwareServices([categoryOffer(id: 'o1', category: 'c1')]);
      await pumpScreen(t, ServiceCategoriesScreen(api: services), size: const Size(320, 568), textScale: 2, lang: lang, brightness: Brightness.dark);
      expect(t.takeException(), isNull);
    });
  }
}
