import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/shell/city_api.dart';
import 'package:zangar_client/shell/city_picker_screen.dart';
import 'package:zangar_client/shell/logged_out_screen.dart';
import 'package:zangar_client/shell/splash_screen.dart';
import 'package:zangar_client/shell/welcome_screen.dart';
import 'package:zangar_client/ui/theme.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/service_details/details_models.dart';
import 'package:zangar_client/home/home_models.dart';

import 'package:zangar_client/app.dart';
import 'booking_test.dart' show FakeBackend, fixedNow, pause, signedIn;
import 'checkout_fakes.dart';
import 'support.dart' show Harness;
import 'orders_fakes.dart';
import 'support/shot.dart';

/// Opt-in design captures against the reference JPEGs in design/home-services/client (see support/shot.dart for the env vars).
/// Fixtures are test data only; network photos cannot load headless (neutral placeholders).
HomeData _home() => HomeData(
      city: const HomeCity(slug: 'almaty', name: 'Алматы'),
      unread: 1,
      banners: const [
        HomeBanner(id: 'b1', title: 'Домашние услуги для вашего дома', subtitle: 'Проверенные мастера, гарантия и безопасная оплата', cta: 'Заказать услугу', action: BannerAction(type: 'catalog')),
        HomeBanner(id: 'b2', title: 'Второй баннер', subtitle: 'Для проверки точек карусели', cta: 'Открыть', action: BannerAction(type: 'catalog')),
        HomeBanner(id: 'b3', title: 'Третий баннер', subtitle: 'Для проверки точек карусели', cta: 'Открыть', action: BannerAction(type: 'catalog')),
      ],
      categories: const [
        HomeCategory(id: 'k1', title: 'Сантехника', icon: 'plumbing'),
        HomeCategory(id: 'k2', title: 'Электрика', icon: 'electrical'),
        HomeCategory(id: 'c3', title: 'Ремонт', icon: 'repair'),
        HomeCategory(id: 'c4', title: 'Уборка', icon: 'cleaning'),
        HomeCategory(id: 'c5', title: 'Сборка мебели', icon: 'furniture'),
        HomeCategory(id: 'c6', title: 'Мелкий ремонт', icon: 'handyman'),
        HomeCategory(id: 'c7', title: 'Климат (кондиционеры)', icon: 'climate'),
        HomeCategory(id: 'c8', title: 'Другие услуги', icon: 'other'),
      ],
      popular: const [
        PopularService(id: 'p1', title: 'Установка смесителя', priceFromTenge: 6000, favorite: false),
        PopularService(id: 'p2', title: 'Монтаж освещения', priceFromTenge: 5000, favorite: false),
      ],
    );

const _svc = [
  ServiceOffer(id: 'p1', title: 'Установка смесителя', summary: 'Установка, замена и подключение смесителей', priceFromTenge: 6000, masterName: 'Алмат С.', rating: 4.9, reviews: 328),
  ServiceOffer(id: 'p2', title: 'Монтаж освещения', summary: 'Люстры, споты, бра', priceFromTenge: 5000, masterName: 'Ерлан С.', rating: 4.8, reviews: 192),
];

void main() {
  testWidgets('P1 home, catalog, orders, profile', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final b = FakeBackend(services: _svc)
      ..unread = 1
      ..homeData = _home();
    final orders = FakeOrdersApi([
      FakeOrder('a1', number: 'Z-784392', status: BookingStatus.inProgress, title: 'Установка смесителя', master: 'Ерлан С.', street: 'ул. Сатпаева, 24, кв. 56'),
      FakeOrder('a2', number: 'Z-784391', status: BookingStatus.assigned, title: 'Замена розетки', master: 'Азамат К.', street: 'ул. Абая, 102'),
    ]);
    await signedIn(t, b, openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c), orders: orders);
    phoneChrome(t);
    await pause(t);
    await shotOf(t, key, '01-home');
    await t.tap(find.byKey(const Key('tab-catalog')));
    await pause(t);
    await shotOf(t, key, '02-catalog');
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await shotOf(t, key, '07-orders');
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await shotOf(t, key, '08-profile');
  });

  Future<void> standalone(WidgetTester t, String name, Widget screen, {ThemeMode mode = ThemeMode.light, bool settle = true}) async {
    await loadShotFonts();
    t.view.physicalSize = shotLogical * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    phoneChrome(t);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: zangarLightTheme(bundledFonts: true),
        darkTheme: zangarDarkTheme(bundledFonts: true),
        themeMode: mode,
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: screen,
      ),
    ));
    await t.pump(const Duration(milliseconds: 100));
    await shotOf(t, key, name, settle: settle);
  }

  testWidgets('P2 auth screens', skip: !shotsEnabled, (t) async {
    await standalone(t, '24-splash', const SplashScreen(), settle: false);
  });
  testWidgets('P2 welcome', skip: !shotsEnabled, (t) async {
    await standalone(t, '25-welcome', WelcomeScreen(onDone: () {}, langCode: 'ru', onLanguage: (_) {}));
  });
  testWidgets('P2 logged out', skip: !shotsEnabled, (t) async {
    await standalone(t, '46-logged-out', LoggedOutScreen(onSignIn: () {}, onContinueAsGuest: () {}));
  });
  testWidgets('P2 city', skip: !shotsEnabled, (t) async {
    await standalone(t, '30-city', CityPickerScreen(api: _Cities(), lang: 'ru', currentSlug: 'almaty'));
  });

  testWidgets('P3 sign-in phone + sms', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    await signedInGuest(t, key);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await shotOf(t, key, '08g-guest-profile');
    final scrollable = find.descendant(of: find.byKey(const Key('guest-profile')), matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(find.byKey(const Key('guest-login')), 200, scrollable: scrollable);
    await t.tap(find.byKey(const Key('guest-login')));
    await pause(t);
    await shotOf(t, key, '26-phone');
    await t.enterText(find.byKey(const Key('phone-field')), '701 999 00 01');
    await t.tap(find.byKey(const Key('sign-in')));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await t.pumpAndSettle();
    await shotOf(t, key, '27-sms');
  });
  testWidgets('P4 details + checkout', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final b = FakeBackend(services: _svc)
      ..unread = 1
      ..homeData = _home()
      ..detailsOverride = const ServiceDetails(
        id: 'p1',
        title: 'Установка смесителя',
        description: 'Установка, замена и подключение смесителей',
        citySlug: 'almaty',
        gallery: [],
        rating: 4.9,
        reviewCount: 328,
        price: ServicePrice(type: PriceType.from, amount: 6000, currency: 'KZT'),
        benefits: [ServiceBenefit(BenefitType.warranty, months: 12), ServiceBenefit(BenefitType.flexibleTime), ServiceBenefit(BenefitType.transparentPrice)],
        included: [IncludedWork(id: '1', title: 'Демонтаж старого смесителя'), IncludedWork(id: '2', title: 'Установка и подключение нового'), IncludedWork(id: '3', title: 'Проверка на протечки'), IncludedWork(id: '4', title: 'Уборка рабочего места')],
        master: RecommendedMaster(id: 'm1', name: 'Алмат С.', specialty: 'Сантехник', experienceYears: 5, rating: 4.9, reviewCount: 328, verified: true, available: true),
        favorite: false,
        orderAvailable: true,
      );
    await signedIn(t, b, openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c));
    phoneChrome(t);
    await pause(t);
    await t.scrollUntilVisible(find.text('Популярные услуги'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Установка смесителя'));
    await pause(t);
    await shotOf(t, key, '03-details');
    await t.tap(find.byKey(const Key('order-button')));
    await pause(t);
    await t.tap(find.byKey(const Key('checkout-time')));
    await pause(t);
    await t.tap(find.byKey(const Key('slot-14:00')));
    await pause(t);
    await shotOf(t, key, '04-checkout-details');
    await t.tap(find.byKey(const Key('checkout-next')));
    await pause(t);
    await shotOf(t, key, '05-checkout-address');
    await t.tap(find.byKey(const Key('checkout-address-field')));
    await pause(t);
    await t.enterText(find.byKey(const Key('address-search')), 'ул. Абая 1');
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.byKey(const Key('use-manual')));
    await pause(t);
    await t.tap(find.byKey(const Key('checkout-next')));
    await pause(t);
    await shotOf(t, key, '32-checkout-confirm');
    await t.tap(find.byKey(const Key('checkout-next')));
    await pause(t);
    await shotOf(t, key, '06-order-placed');
  });

  testWidgets('P5 search', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final b = FakeBackend(services: _svc)..homeData = _home();
    await signedIn(t, b, openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c));
    phoneChrome(t);
    await pause(t);
    await t.tap(find.byType(TextField).first);
    await pause(t);
    await t.enterText(find.byType(TextField).first, 'Смес');
    await t.pump(const Duration(milliseconds: 600));
    await pause(t);
    await shotOf(t, key, '31-search');
  });

  testWidgets('P6 order history', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final orders = FakeOrdersApi([
      FakeOrder('a1', number: 'Z-784392', status: BookingStatus.inProgress, title: 'Установка смесителя', master: 'Ерлан С.', street: 'ул. Сатпаева, 24, кв. 56', events: ['create', 'assign', 'en_route', 'start']),
    ]);
    await signedIn(t, FakeBackend(services: _svc), openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c), orders: orders);
    phoneChrome(t);
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await t.tap(find.byKey(const Key('order-card-a1')));
    await pause(t);
    await shotOf(t, key, '11-order-history');
  });

}

class _Cities implements CitiesApi {
  @override
  Future<List<CityOption>> cities(String lang) async => const [CityOption(slug: 'almaty', name: 'Алматы'), CityOption(slug: 'astana', name: 'Астана'), CityOption(slug: 'shymkent', name: 'Шымкент'), CityOption(slug: 'karaganda', name: 'Караганда'), CityOption(slug: 'aktobe', name: 'Актобе'), CityOption(slug: 'pavlodar', name: 'Павлодар')];
  @override
  Future<void> setCity(String slug) async {}
}

Future<void> signedInGuest(WidgetTester t, GlobalKey key) async {
  t.view.physicalSize = shotLogical * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  phoneChrome(t);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  final h = Harness();
  final b = FakeBackend(services: _svc)..homeData = _home();
  await t.pumpWidget(RepaintBoundary(key: key, child: ZangarApp(controller: h.controller, catalog: b, api: b, now: () => fixedNow, picker: FakePicker(), uploader: FakeUploader(), location: FakeLocation(), mapBuilder: FakeMapHandle().builder, orders: FakeOrdersApi(), ordersPoll: Duration.zero)));
  await h.controller.bootstrap();
  await t.pumpAndSettle();
}
