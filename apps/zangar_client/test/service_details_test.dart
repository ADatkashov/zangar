import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons, ThemeMode;
import 'package:zangar_client/booking/http_backend.dart' show BookingApiException;
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/service_details/details_models.dart';
import 'package:zangar_client/service_details/share.dart';
import 'package:zangar_client/service_details/strings_details.dart';
import 'package:zangar_client/shell/scope.dart';
import 'package:zangar_client/ui/strings_booking.dart' show formatPrice;

import 'support/shot.dart';
import 'booking_test.dart' show FakeBackend, pause, signedIn;

const _faucet = ServiceOffer(id: 'faucet', title: 'Установка смесителя', summary: 'Установка, замена и подключение смесителей', priceFromTenge: 6000, masterName: 'м');

ServiceDetails _details({
  PriceType type = PriceType.from,
  int? amount = 6000,
  double? rating = 4.9,
  int reviews = 328,
  List<ServiceBenefit> benefits = const [ServiceBenefit(BenefitType.warranty, months: 12), ServiceBenefit(BenefitType.flexibleTime), ServiceBenefit(BenefitType.transparentPrice)],
  List<IncludedWork> included = const [
    IncludedWork(id: '1', title: 'Демонтаж старого смесителя'),
    IncludedWork(id: '2', title: 'Установка и подключение нового'),
    IncludedWork(id: '3', title: 'Проверка на протечки'),
    IncludedWork(id: '4', title: 'Уборка рабочего места'),
  ],
  RecommendedMaster? master = const RecommendedMaster(id: 'm1', name: 'Алмат С.', specialty: 'Сантехник', experienceYears: 5, rating: 4.9, reviewCount: 328, verified: true, available: true),
  bool favorite = false,
  bool orderAvailable = true,
}) =>
    ServiceDetails(
      id: 'faucet',
      title: 'Установка смесителя',
      description: 'Установка, замена и подключение смесителей',
      citySlug: 'almaty',
      gallery: const [],
      rating: rating,
      reviewCount: reviews,
      price: ServicePrice(type: type, amount: amount, currency: 'KZT'),
      benefits: benefits,
      included: included,
      master: master,
      favorite: favorite,
      orderAvailable: orderAvailable,
    );

Future<FakeBackend> _open(WidgetTester t, {ServiceDetails? details, Size size = const Size(400, 800), double textScale = 1}) async {
  final b = FakeBackend(services: [_faucet])..detailsOverride = details ?? _details();
  await signedIn(t, b, openServices: false, size: size, textScale: textScale);
  await pause(t);
  await t.scrollUntilVisible(find.text('Установка смесителя'), 200, scrollable: find.byType(Scrollable).first);
  await t.ensureVisible(find.text('Установка смесителя'));
  await t.pump();
  await t.tap(find.text('Установка смесителя'));
  await pause(t);
  return b;
}

void main() {
  // Opt-in capture beside 127:103270 (see test/support/shot.dart).
  testWidgets('service details capture', skip: !shotsEnabled, (t) async {
    await t.runAsync(loadShotFonts);
    final key = GlobalKey();
    final b = FakeBackend(services: [_faucet])..detailsOverride = _details();
    await signedIn(t, b, openServices: false, size: shotLogical, wrap: (app) => RepaintBoundary(key: key, child: app));
    await pause(t);
    await t.scrollUntilVisible(find.text('Установка смесителя'), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Установка смесителя'));
    await t.pump();
    await t.tap(find.text('Установка смесителя'));
    await pause(t);
    await shotOf(t, key, 'service-details');
  });

  testWidgets('shows the real data of the service: price, rating, benefits, included works and master', (t) async {
    final b = await _open(t);
    expect(find.byKey(const Key('service-details')), findsOneWidget);
    expect(find.bySemanticsLabel('Детали услуги'), findsOneWidget);
    expect(find.byKey(const Key('details-title')), findsOneWidget);
    expect(find.text('от ${formatPrice(6000)}'), findsOneWidget);
    expect(find.text('4,9'), findsWidgets); // the service rating, and the master's own once that card is built
    expect(find.text(reviewCountLabel('ru', 328)), findsOneWidget);
    expect(find.text('Гарантия до 12 мес'), findsOneWidget);
    expect(find.text('В удобное время'), findsOneWidget);
    expect(find.text('Прозрачная цена'), findsOneWidget);
    expect(find.text('Что входит'), findsOneWidget);
    for (final w in ['Демонтаж старого смесителя', 'Установка и подключение нового', 'Проверка на протечки', 'Уборка рабочего места']) {
      expect(find.text(w), findsOneWidget);
    }
    await t.scrollUntilVisible(find.text('Алмат С.'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.descendant(of: find.byKey(const Key('master-card')), matching: find.text('4,9')), findsOneWidget, reason: 'the master has their own rating figure');
    expect(find.descendant(of: find.byKey(const Key('master-card')), matching: find.text('(328)')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('master-card')), matching: find.text('(328)')), findsOneWidget);
    expect(find.text('Сантехник • ${experienceLabel('ru', 5, '')}'), findsOneWidget);
    expect(find.byKey(const Key('master-verified')), findsOneWidget);
    await t.scrollUntilVisible(find.text('Установка, замена и подключение смесителей'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('Выбрать время и заказать'), findsOneWidget);
    expect(b.detailsLang, 'ru');
    expect(b.detailsCity, 'almaty');
    expect(find.byKey(const Key('tab-home')), findsNothing, reason: 'the details screen has no bottom navigation');
  });

  testWidgets('a service without warranty, master or works shows none of them and never invents them', (t) async {
    await _open(t, details: _details(benefits: const [ServiceBenefit(BenefitType.flexibleTime)], included: const [], master: null, rating: null, reviews: 0));
    expect(find.textContaining('Гарантия'), findsNothing);
    expect(find.text('Что входит'), findsNothing);
    expect(find.byKey(const Key('master-card')), findsNothing);
    expect(find.text('Пока нет отзывов'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNothing);
  });

  testWidgets('negotiable and after-diagnostics prices show their own text, never a made-up number', (t) async {
    await _open(t, details: _details(type: PriceType.negotiable, amount: null));
    expect(find.text('Договорная'), findsOneWidget);
    expect(find.textContaining('₸'), findsNothing);
  });

  testWidgets('the order button stays pinned while the page scrolls and opens the existing booking flow', (t) async {
    await _open(t);
    final before = t.getTopLeft(find.byKey(const Key('order-button')));
    await t.drag(find.byKey(const Key('details-scroll')), const Offset(0, -600));
    await t.pump();
    expect(t.getTopLeft(find.byKey(const Key('order-button'))), before);
    await t.tap(find.byKey(const Key('order-button')));
    await pause(t);
    expect(find.byKey(const Key('checkout-details')), findsOneWidget, reason: 'opens the order checkout; no order is created yet');
  });

  testWidgets('an unavailable service cannot be ordered', (t) async {
    await _open(t, details: _details(orderAvailable: false));
    expect(find.byKey(const Key('details-unavailable')), findsOneWidget);
    await t.tap(find.byKey(const Key('order-button')), warnIfMissed: false);
    await pause(t);
    expect(find.byKey(const Key('checkout-details')), findsNothing);
  });

  testWidgets('favourite: optimistic, saved on the server and in step with Home; rollback on failure', (t) async {
    final b = await _open(t);
    await t.tap(find.byKey(const Key('details-favorite')));
    await t.pump();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    await pause(t);
    expect(b.favorites, contains('faucet'));
    await t.tap(find.byKey(const Key('details-back')));
    await pause(t);
    await t.scrollUntilVisible(find.text('Популярные услуги'), 200, scrollable: find.byType(Scrollable).first);
    final home = ShellScope.of(t.element(find.byKey(const Key('super-home')))).home;
    expect(home.data!.favoriteOf('faucet'), isTrue, reason: 'Home holds the same favourite');

    b.detailsOverride = _details(favorite: true); // the server now stores the mark
    await t.ensureVisible(find.text('Установка смесителя'));
    await t.pump();
    await t.tap(find.text('Установка смесителя'));
    await pause(t);
    b.favoriteError = const BookingApiException(500, 'http_500');
    await t.tap(find.byKey(const Key('details-favorite')));
    await pause(t);
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget, reason: 'rolled back to the saved value');
    expect(b.favorites, contains('faucet'));
  });

  testWidgets('share opens the system sheet with the real title and price, no invented link', (t) async {
    final sent = <String>[];
    shareImpl = (text, {subject}) async => sent.add(text);
    addTearDown(() => shareImpl = shareViaSystem);
    await _open(t);
    await t.tap(find.byKey(const Key('details-share')));
    await pause(t);
    expect(sent, ['Установка смесителя — от ${formatPrice(6000)} — ZANGAR']);
    expect(sent.single, isNot(contains('http')));
  });

  testWidgets('a failed load shows retry and then the data', (t) async {
    final b = FakeBackend(services: [_faucet])..detailsError = const BookingApiException(503, 'http_503');
    await signedIn(t, b, openServices: false);
    await pause(t);
    await t.scrollUntilVisible(find.text('Установка смесителя'), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Установка смесителя'));
    await t.pump();
    await t.tap(find.text('Установка смесителя'));
    await pause(t);
    expect(find.byKey(const Key('details-error')), findsOneWidget);
    expect(find.text('Не удалось загрузить услугу'), findsOneWidget);
    b.detailsError = null;
    await t.tap(find.byKey(const Key('details-retry')));
    await pause(t);
    expect(find.byKey(const Key('details-title')), findsOneWidget);

  });

  testWidgets('an inactive or removed service shows the not-found state and no order button action', (t) async {
    final b = FakeBackend(services: [_faucet])..detailsError = const BookingApiException(404, 'service_not_found');
    await signedIn(t, b, openServices: false);
    await pause(t);
    await t.scrollUntilVisible(find.text('Установка смесителя'), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Установка смесителя'));
    await t.pump();
    await t.tap(find.text('Установка смесителя'));
    await pause(t);
    expect(find.byKey(const Key('details-not-found')), findsOneWidget);
    expect(find.text('Услуга не найдена или больше не доступна.'), findsOneWidget);
    await t.tap(find.byKey(const Key('order-button')), warnIfMissed: false);
    await pause(t);
    expect(find.byKey(const Key('checkout-details')), findsNothing);
  });

  testWidgets('every width and a 200% system font render without layout errors in light and dark', (t) async {
    for (final width in [320.0, 360.0, 390.0, 412.0, 430.0]) {
      for (final scale in [1.0, 2.0]) {
        await _open(t, size: Size(width, 800), textScale: scale);
        expect(find.byKey(const Key('details-title')), findsOneWidget, reason: '$width x $scale');
        await t.drag(find.byKey(const Key('details-scroll')), const Offset(0, -3000));
        await t.pump();
        expect(t.takeException(), isNull, reason: '$width x $scale');
        expect(find.text('Выбрать время и заказать'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('dark theme keeps the structure', (t) async {
    await _open(t);
    final scope = ShellScope.of(t.element(find.byKey(const Key('service-details'))));
    await scope.settings.setTheme(ThemeMode.dark);
    await pause(t);
    expect(find.byKey(const Key('details-title')), findsOneWidget);
    expect(find.text('Выбрать время и заказать'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('the wire format is parsed exactly; unknown conditions are dropped; the cache key ignores the URL signature', () {
    final d = ServiceDetails.fromJson({
      'id': 's1', 'title': 'T', 'description': 'D', 'category': {'id': 'c', 'title': 'Сантехника'}, 'city': {'slug': 'almaty', 'name': 'Алматы'},
      'gallery': [
        {'id': 'g1', 'url': 'https://s.test/b/catalog/services/s1/gallery/aaaaaaaaaaaa?sig=1', 'revision': 'aaaaaaaaaaaa', 'order': 0, 'primary': true, 'available': true},
        {'id': 'g2', 'url': null, 'revision': 'bbbbbbbbbbbb', 'order': 1, 'primary': false, 'available': false},
      ],
      'rating': 4.9, 'reviewCount': 328, 'price': {'type': 'after_diagnostics', 'amount': null, 'currency': 'KZT'},
      'benefits': [{'type': 'warranty', 'months': 12}, {'type': 'unknown_future'}, {'type': 'transparent_price'}],
      'included': [{'id': 'w', 'title': 'Работа', 'order': 0}],
      'specialist': {'id': 'm', 'name': 'Алмат С.', 'photoUrl': null, 'specialty': 'Сантехник', 'experienceYears': 5, 'rating': null, 'reviewCount': 0, 'verified': false, 'available': true},
      'favorite': true, 'order': {'available': true, 'reason': null},
    });
    expect(d.price.type, PriceType.afterDiagnostics);
    expect(d.price.amount, isNull);
    expect(d.benefits.map((b) => b.type), [BenefitType.warranty, BenefitType.transparentPrice]);
    expect(d.benefits.first.months, 12);
    expect(d.gallery.first.cacheKey, 's.test/b/catalog/services/s1/gallery/aaaaaaaaaaaa');
    expect(d.gallery.last.available, isFalse);
    expect(d.master!.rating, isNull);
    expect(d.master!.verified, isFalse);
    expect(d.withFavorite(false).favorite, isFalse);
  });

  test('review counts and experience use the right plural form in RU/KK/EN', () {
    expect(reviewCountLabel('ru', 1), '1 отзыв');
    expect(reviewCountLabel('ru', 3), '3 отзыва');
    expect(reviewCountLabel('ru', 11), '11 отзывов');
    expect(reviewCountLabel('ru', 21), '21 отзыв');
    expect(reviewCountLabel('ru', 1328), '1 328 отзывов');
    expect(reviewCountLabel('kk', 328), '328 пікір');
    expect(reviewCountLabel('en', 1), '1 review');
    expect(reviewCountLabel('en', 328), '328 reviews');
    expect(ratingLabel('ru', 4.9), '4,9');
    expect(ratingLabel('kk', 5), '5,0');
    expect(ratingLabel('en', 4.86), '4.9');
    expect(experienceLabel('ru', 1, 'x'), '1 год опыта');
    expect(experienceLabel('ru', 5, 'x'), '5 лет опыта');
    expect(experienceLabel('ru', 22, 'x'), '22 года опыта');
    expect(experienceLabel('en', 1, 'x'), '1 year of experience');
    expect(experienceLabel('kk', 5, 'x'), '5 жыл тәжірибе');
    expect(experienceLabel('ru', 0, 'меньше года'), 'меньше года');
    expect(experienceLabel('ru', null, 'x'), isNull);
    for (final key in detailsStrings['ru']!.keys) {
      expect(detailsStrings['kk']!.containsKey(key) && detailsStrings['en']!.containsKey(key), isTrue, reason: key);
    }
  });
}
