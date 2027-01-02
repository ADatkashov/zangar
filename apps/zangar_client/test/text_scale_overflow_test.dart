import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/service_details/details_models.dart';
import 'package:zangar_client/shell/scope.dart';

import 'booking_test.dart' show FakeBackend, pause, signedIn;
import 'support/shell_steps.dart';

/// A 360x800 dp phone at 100/150/200% system text in RU, KK and EN: no framework exception on the main purchase path
/// (home -> catalog -> service -> checkout details -> address -> confirmation) and every primary CTA can be scrolled on screen.
const _size = Size(360, 800);

const _long = ServiceOffer(
  id: 'el',
  title: 'Электромонтажные работы повышенной сложности с выездом',
  summary: 'Замена розеток, установка светильников, прокладка проводки и подключение бытовой техники',
  priceFromTenge: 8000,
  masterName: 'Ерлан Сейтов-Ахметжанов',
  rating: 4.9,
  reviews: 128,
  included: ['Замена розеток и выключателей по всей квартире', 'Установка светильников'],
  hours: 'Пн–Сб 09:00–20:00',
  city: 'almaty',
  categoryId: 'k1',
);

const _home = HomeData(
  city: HomeCity(slug: 'almaty', name: 'Алматы'),
  unread: 3,
  banners: [HomeBanner(id: 'b1', title: 'Домашние услуги для вашего дома с гарантией качества', subtitle: 'Проверенные мастера, гарантия и безопасная оплата для каждого заказа', cta: 'Заказать услугу прямо сейчас', action: BannerAction(type: 'catalog'))],
  categories: [
    HomeCategory(id: 'k1', title: 'Сантехника и отопление', icon: 'plumbing'),
    HomeCategory(id: 'k2', title: 'Электрика (под ключ)', icon: 'electrical'),
    HomeCategory(id: 'k3', title: 'Климат (кондиционеры)', icon: 'climate'),
    HomeCategory(id: 'k4', title: 'Другие услуги', icon: 'other'),
  ],
  popular: [PopularService(id: 'el', title: 'Электромонтажные работы повышенной сложности с выездом', priceFromTenge: 8000, favorite: false)],
);

const _details = ServiceDetails(
  id: 'el',
  title: 'Электромонтажные работы повышенной сложности с выездом',
  description: 'Замена розеток, установка светильников, прокладка проводки и подключение бытовой техники',
  citySlug: 'almaty',
  gallery: [],
  rating: 4.9,
  reviewCount: 128,
  price: ServicePrice(type: PriceType.from, amount: 8000, currency: 'KZT'),
  benefits: [ServiceBenefit(BenefitType.warranty, months: 12), ServiceBenefit(BenefitType.flexibleTime), ServiceBenefit(BenefitType.transparentPrice)],
  included: [IncludedWork(id: '1', title: 'Замена розеток и выключателей по всей квартире с проверкой проводки')],
  master: RecommendedMaster(id: 'm1', name: 'Ерлан Сейтов-Ахметжанов', specialty: 'Электрик высшей категории', experienceYears: 12, rating: 4.9, reviewCount: 328, verified: true, available: true),
  favorite: false,
  orderAvailable: true,
);

/// Fails with the full diagnostics (which widget overflowed) when the framework reported an exception.
void _clean(WidgetTester t, String where) {
  final e = t.takeException();
  if (e != null) fail('$where: ${e is FlutterError ? e.toStringDeep() : e}');
}

/// Scrolls [key] into view and asserts it lies inside the 360x800 screen, then taps it.
Future<void> _cta(WidgetTester t, String key, String where, {bool tap = true}) async {
  final f = find.byKey(Key(key));
  expect(f, findsWidgets, reason: '$where: $key exists');
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  final r = t.getRect(f.first);
  const screen = Rect.fromLTWH(0, 0, 360, 800);
  expect(screen.contains(r.center), isTrue, reason: '$where: $key on screen, got $r');
  expect(r.width, lessThanOrEqualTo(360), reason: '$where: $key not wider than the screen');
  _clean(t, where);
  if (tap) {
    await t.tap(f.first);
    await pause(t);
  }
}

void main() {
  for (final lang in ['ru', 'kk', 'en']) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('purchase path: $lang at ${(scale * 100).round()}% text, 360x800', (t) async {
        final b = FakeBackend(services: [_long])
          ..homeData = _home
          ..detailsOverride = _details;
        await signedIn(t, b, openServices: false, size: _size, textScale: scale);
        ShellScope.of(t.element(find.byKey(const Key('super-home')))).settings.setLanguage(lang);
        await pause(t);
        final w = '$lang x$scale';

        _clean(t, 'home $w');
        await t.drag(find.byKey(const Key('super-home')), const Offset(0, -2000));
        await t.pumpAndSettle();
        _clean(t, 'home scrolled $w');
        await t.drag(find.byKey(const Key('super-home')), const Offset(0, 4000));
        await t.pumpAndSettle();
        await showOnHome(t, 'category-tile-k1');
        await _cta(t, 'category-tile-k1', 'home $w');
        _clean(t, 'catalog $w');

        await _cta(t, 'service-el', 'catalog $w');
        _clean(t, 'details $w');
        await t.drag(find.byKey(const Key('details-scroll')), const Offset(0, -3000));
        await t.pumpAndSettle();
        _clean(t, 'details scrolled $w');
        await _cta(t, 'order-button', 'details $w');

        expect(find.byKey(const Key('checkout-details')), findsOneWidget, reason: 'checkout $w');
        await _cta(t, 'checkout-time', 'checkout details $w');
        _clean(t, 'time sheet $w');
        await _cta(t, 'slot-14:00', 'time sheet $w');
        await _cta(t, 'checkout-address-row', 'checkout details $w');

        expect(find.byKey(const Key('checkout-address')), findsOneWidget, reason: 'address $w');
        await _cta(t, 'checkout-address-field', 'address $w');
        await t.enterText(find.byKey(const Key('address-search')), 'ул. Абая 1');
        await t.pump(const Duration(milliseconds: 600));
        await pause(t);
        _clean(t, 'address search $w');
        await _cta(t, 'use-manual', 'address search $w');
        await _cta(t, 'checkout-next', 'address $w');

        await _cta(t, 'checkout-description-row', 'checkout details $w');
        _clean(t, 'description $w');
        await _cta(t, 'checkout-next', 'description $w');

        await t.drag(find.byKey(const Key('checkout-details')), const Offset(0, -3000));
        await t.pumpAndSettle();
        _clean(t, 'checkout scrolled $w');
        await _cta(t, 'checkout-next', 'checkout details $w');

        expect(find.byKey(const Key('order-placed')), findsOneWidget, reason: 'placed $w');
        await _cta(t, 'checkout-next', 'placed $w', tap: false);
        _clean(t, 'placed $w');
      });
    }
  }
}
