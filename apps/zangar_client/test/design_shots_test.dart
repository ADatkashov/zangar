import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_design/zangar_design.dart' show ZV31IconButton;
import 'package:zangar_client/ui/client_theme.dart';
import 'package:zangar_client/account/account_widgets.dart';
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
import 'package:zangar_client/booking/repository.dart' show NotConnectedBackend;
import 'package:zangar_client/catalog/catalog_repository.dart' show CatalogService, CatalogServicePage;
import 'package:zangar_client/checkout/scope.dart' show CheckoutScope;
import 'package:zangar_client/home/home_controller.dart' show HomeController;
import 'package:zangar_client/search/search_api.dart' show SearchApi;
import 'package:zangar_client/search/search_models.dart' show CatalogCompany, CatalogMaster, CompanyPage, MasterPage;
import 'package:zangar_client/search/search_screen.dart' show SearchScreen;
import 'package:zangar_client/shell/address_book.dart' show AddressBook;
import 'package:zangar_client/shell/app_settings.dart' show AppSettings;
import 'package:zangar_client/shell/scope.dart' show ShellScope;
import 'package:zangar_client/shell/user_profile.dart' show UserProfile;
import 'package:zangar_client/favorites/favorites_screen.dart';
import 'package:zangar_client/orders/orders_models.dart' show EstimateLineData, OrderPhotoRef;
import 'package:zangar_client/payments/payment_history_screen.dart';
import 'package:zangar_client/payments/payment_methods_screen.dart';
import 'package:zangar_client/payments/payment_screen.dart';
import 'package:zangar_client/payments/payments_api.dart';
import 'package:zangar_client/security/security_api.dart' show SecurityCredential, SecuritySession;
import 'package:zangar_client/security/security_screen.dart';
import 'package:zangar_client/disputes/threads_api.dart' show DisputeThreadRef, SupportThreadRef, ThreadMessage, ThreadPhotoRef;
import 'package:zangar_client/shell/notification_center.dart' show AppNotification, NotificationCenter;
import 'package:zangar_client/shell/support_center.dart' show SupportCenter, SupportRequest, SupportCategory;
import 'package:zangar_design/zangar_design.dart' show CityTime;
import 'booking_test.dart' show FakeBackend, fixedNow, pause, signedIn;
import 'checkout_fakes.dart';
import 'favorites_test.dart' show FakeFavoritesApi;
import 'notifications_test.dart' show FakeNotifications;
import 'security_test.dart' show FakePasskeys, FakeSecurityApi;
import 'package:zangar_phone_signin/zangar_phone_signin.dart';
import 'support.dart' show Harness;
import 'orders_fakes.dart';
import 'support/fake_direct_payments.dart';
import 'support/shot.dart';
import 'support_test.dart' show FakeSupport;
import 'threads_test.dart' show FakeThreadsApi;

import '../../../packages/zangar_app_lock/test/support/fakes.dart';
import 'support/shell_steps.dart';
import 'support/stars.dart';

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
  ServiceOffer(id: 'p1', title: 'Установка смесителя', summary: 'Установка, замена и подключение смесителей', priceFromTenge: 6000, masterName: 'Алмат С.', rating: 4.9, reviews: 328, city: 'almaty'),
  ServiceOffer(id: 'p2', title: 'Монтаж освещения', summary: 'Люстры, споты, бра', priceFromTenge: 5000, masterName: 'Ерлан С.', rating: 4.8, reviews: 192, city: 'almaty'),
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
    await openCatalogTab(t);
    await pause(t);
    await shotOf(t, key, '02-catalog');
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await shotOf(t, key, '07-orders');
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await shotOf(t, key, '08-profile');
  });

  Future<void> standalone(WidgetTester t, String name, Widget screen, {ThemeMode mode = ThemeMode.light, bool settle = true, Passkeys? passkeys, AppLock? lock}) async {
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
        theme: clientTheme(Brightness.light),
        darkTheme: clientTheme(Brightness.dark),
        themeMode: Platform.environment['ZANGAR_DARK'] == '1' ? ThemeMode.dark : mode,
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: passkeys == null && lock == null
            ? null
            : (context, child) {
                final app = passkeys == null ? child! : PasskeyScope(passkeys: passkeys, child: child!);
                return lock == null ? app : AppLockScope(lock: lock, child: app);
              },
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
    await standalone(t, '25-welcome', WelcomeScreen(onDone: () {}, onSignIn: () {}));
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
    await t.pump();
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
    await t.ensureVisible(find.text('Установка смесителя'));
    await pause(t);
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
    await t.ensureVisible(find.byKey(const Key('checkout-description-row')));
    await t.tap(find.byKey(const Key('checkout-description-row')));
    await pause(t);
    await t.enterText(find.byKey(const Key('checkout-description')), 'Течёт смеситель на кухне. Нужна замена.');
    await pause(t);
    await t.tap(find.byKey(const Key('checkout-next')));
    await pause(t);
    await t.ensureVisible(find.byKey(const Key('checkout-address-row')));
    await t.tap(find.byKey(const Key('checkout-address-row')));
    await pause(t);
    await t.tap(find.byKey(const Key('checkout-address-field')));
    await pause(t);
    await t.enterText(find.byKey(const Key('address-search')), 'ул. Абая 1');
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.byKey(const Key('use-manual')));
    await pause(t);
    await shotOf(t, key, '05-checkout-address');
    await t.tap(find.byKey(const Key('checkout-next')));
    await pause(t);
    await shotOf(t, key, '32-checkout-filled');
    await t.tap(find.byKey(const Key('checkout-next')));
    await pause(t);
    await shotOf(t, key, '06-order-placed');
  });

  testWidgets('P5 search', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    t.view.physicalSize = shotLogical * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    phoneChrome(t);
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: zangarLightTheme(bundledFonts: true),
        darkTheme: zangarDarkTheme(bundledFonts: true),
        themeMode: Platform.environment['ZANGAR_DARK'] == '1' ? ThemeMode.dark : ThemeMode.light,
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ShellScope(
          settings: AppSettings(),
          addresses: AddressBook(),
          profile: UserProfile(),
          notifications: NotificationCenter(),
          support: SupportCenter(),
          home: HomeController(const NotConnectedBackend()),
          child: CheckoutScope(
            picker: FakePicker(),
            uploader: FakeUploader(),
            location: FakeLocation(),
            mapBuilder: FakeMapHandle().builder,
            child: SearchScreen(api: _ShotSearchApi(), initialQuery: 'Сантехник', city: 'almaty'),
          ),
        ),
      ),
    ));
    await t.pumpAndSettle();
    await shotOf(t, key, '31-search');
  });

  testWidgets('P6 order history', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final orders = FakeOrdersApi([
      FakeOrder('a1', number: 'Z-784392', status: BookingStatus.inProgress, title: 'Установка смесителя', master: 'Ерлан С.', street: 'ул. Сатпаева, 24, кв. 56', events: ['create', 'assign', 'accept', 'depart', 'start'], photos: const [
        OrderPhotoRef(id: 'ph1', kind: 'before'),
        OrderPhotoRef(id: 'ph2', kind: 'evidence'),
        OrderPhotoRef(id: 'ph3', kind: 'after'),
      ]),
    ]);
    await signedIn(t, FakeBackend(services: _svc), openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c), orders: orders);
    phoneChrome(t);
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await t.tap(find.byKey(const Key('order-card-a1')));
    await pause(t);
    await shotOf(t, key, '11-order-history');
  });

  testWidgets('P7 notifications and empty orders', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final now = CityTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final api = FakeNotifications([
      AppNotification(id: 4, bookingId: 'b4', serviceTitle: 'Установка смесителя', status: BookingStatus.completed, at: today.add(const Duration(hours: 7)), read: false, action: 'complete', orderNumber: 'Z-784392'),
      AppNotification(id: 3, bookingId: 'b3', serviceTitle: 'Замена розетки', status: BookingStatus.inProgress, at: today.add(const Duration(hours: 6)), read: false, action: 'message'),
      AppNotification(id: 2, bookingId: 'b2', serviceTitle: 'Монтаж освещения', status: BookingStatus.confirmed, at: today.subtract(const Duration(days: 1, hours: -18)), read: true, action: 'reschedule', orderNumber: 'Z-784392', detail: '${today.subtract(const Duration(days: 1)).toIso8601String().substring(0, 11)}14:00:00+05:00'),
      AppNotification(id: 1, bookingId: 'b1', serviceTitle: 'Электрик', status: BookingStatus.cancelled, at: today.subtract(const Duration(days: 5, hours: -10)), read: true, action: 'cancel', orderNumber: 'Z-784391'),
    ]);
    final center = NotificationCenter(remote: api);
    await signedIn(t, FakeBackend(services: _svc)..homeData = _home(), openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c), notifications: center, orders: FakeOrdersApi());
    phoneChrome(t);
    await pause(t);
    await t.tap(find.byKey(const Key('open-notifications')));
    await pause(t);
    await shotOf(t, key, '18-notifications');
    await t.binding.handlePopRoute();
    await pause(t);
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await shotOf(t, key, '48-empty-orders');
  });

  testWidgets('P7 profile destinations: addresses, support, settings, logout', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final supportApi = FakeSupport()
      ..stored.addAll([
        SupportRequest(id: 's2', category: SupportCategory.order, message: 'Мастер не приехал вовремя, что делать?', answered: true, createdAt: DateTime(2026, 12, 2, 12), reply: 'Мастер уже в пути, ожидайте до 15:00.', repliedAt: DateTime(2026, 12, 2, 13)),
        SupportRequest(id: 's1', category: SupportCategory.payment, message: 'Дубликат списания по заказу Z-784390', answered: false, createdAt: DateTime(2026, 12, 1, 9)),
      ]);
    await signedIn(t, FakeBackend(services: _svc)..homeData = _home(), openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c), support: SupportCenter(remote: supportApi));
    phoneChrome(t);
    await pause(t);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await t.tap(find.byKey(const Key('menu-addresses')));
    await pause(t);
    await t.tap(find.byKey(const Key('add-address')));
    await pause(t);
    await shotOf(t, key, '33-add-address');
    await t.enterText(find.byKey(const Key('address-street')), 'ул. Сатпаева, 45');
    await t.enterText(find.byKey(const Key('address-apartment')), '12');
    await t.enterText(find.byKey(const Key('address-entrance')), '2');
    await t.enterText(find.byKey(const Key('address-floor')), '5');
    await t.tap(find.byKey(const Key('address-save')));
    await pause(t);
    await shotOf(t, key, '19-addresses');
    await t.tap(find.byType(BackButton).evaluate().isNotEmpty ? find.byType(BackButton) : find.byKey(const Key('checkout-back')).evaluate().isNotEmpty ? find.byKey(const Key('checkout-back')) : find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
    await pause(t);
    await t.ensureVisible(find.byKey(const Key('menu-support')));
    await t.tap(find.byKey(const Key('menu-support')));
    await pause(t);
    await shotOf(t, key, '41-support-hub');
    await t.tap(find.byKey(const Key('support-faq')));
    await pause(t);
    await t.tap(find.byKey(const Key('faq-faqCancelQ')));
    await t.pumpAndSettle();
    await shotOf(t, key, '45-faq');
    await t.tap(find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
    await pause(t);
    await t.tap(find.byKey(const Key('support-create')));
    await pause(t);
    await shotOf(t, key, '42-create-appeal');
    await t.tap(find.byType(BackButton).evaluate().isNotEmpty ? find.byType(BackButton) : find.byKey(const Key('checkout-back')).evaluate().isNotEmpty ? find.byKey(const Key('checkout-back')) : find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
    await pause(t);
    await t.tap(find.byKey(const Key('support-appeals')));
    await pause(t);
    await t.pumpAndSettle();
    await shotOf(t, key, '43-my-appeals');
    await t.tap(find.byType(BackButton).evaluate().isNotEmpty ? find.byType(BackButton) : find.byKey(const Key('checkout-back')).evaluate().isNotEmpty ? find.byKey(const Key('checkout-back')) : find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
    await pause(t);
    await t.tap(find.byType(BackButton).evaluate().isNotEmpty ? find.byType(BackButton) : find.byKey(const Key('checkout-back')).evaluate().isNotEmpty ? find.byKey(const Key('checkout-back')) : find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
    await pause(t);
    await t.ensureVisible(find.byKey(const Key('menu-settings')));
    await t.tap(find.byKey(const Key('menu-settings')));
    await pause(t);
    await shotOf(t, key, '34-settings');
    await t.tap(find.byKey(const Key('settings-language-row')));
    await pause(t);
    await shotOf(t, key, '35-language');
    await t.tap(find.byType(BackButton).evaluate().isNotEmpty ? find.byType(BackButton) : find.byKey(const Key('checkout-back')).evaluate().isNotEmpty ? find.byKey(const Key('checkout-back')) : find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
    await pause(t);
    await t.tap(find.byKey(const Key('settings-theme-row')));
    await pause(t);
    await shotOf(t, key, '37-theme');
    await t.tap(find.byType(BackButton).evaluate().isNotEmpty ? find.byType(BackButton) : find.byKey(const Key('checkout-back')).evaluate().isNotEmpty ? find.byKey(const Key('checkout-back')) : find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
    await pause(t);
    await t.tap(find.byKey(const Key('settings-logout')));
    await pause(t);
    await shotOf(t, key, '45-logout-dialog');
    await t.tap(find.byKey(const Key('logout-cancel')));
    await pause(t);
  });

  testWidgets('P8 standalone payments, security, favorites', skip: !shotsEnabled, (t) async {
    final payments = _FakePaymentsApi();
    await standalone(
      t,
      '09-pay',
      PaymentScreen(
        api: payments,
        orderId: 'o1',
        orderNumber: 'Z-100043',
        amountTenge: 6000,
        serviceTitle: 'Установка смесителя',
        serviceCategory: 'Сантехника',
        slotLabel: 'Завтра, 9 дек., 18:00 – 20:00',
        streetLabel: 'ул. Сатпаева, 24, кв. 56',
      ),
    );
    await standalone(t, '21-pay-methods', PaymentMethodsScreen(api: payments));
    await standalone(t, '09-history', PaymentHistoryScreen(api: payments));
    final security = FakeSecurityApi()
      ..sessionList = [
        SecuritySession(id: '11111111-1111-4111-8111-111111111111', ipAddress: '1.2.3.4', startedAt: DateTime(2026, 12, 12, 10), lastAccessAt: DateTime(2026, 12, 12, 11), clients: const ['zangar-client'], current: true),
        SecuritySession(id: '22222222-2222-4222-8222-222222222222', ipAddress: '5.6.7.8', startedAt: DateTime(2026, 12, 11, 10), lastAccessAt: DateTime(2026, 12, 11, 11), clients: const ['zangar-client'], current: false),
      ]
      ..credentialList = const [
        SecurityCredential(id: '33333333-3333-4333-8333-333333333333', type: 'password'),
        SecurityCredential(id: '44444444-4444-4444-8444-444444444444', type: 'webauthn-passwordless', label: 'Pixel'),
      ];
    await standalone(t, '38-security', SecurityScreen(api: security));
    // The same screen with the biometric lock installed, and the lock's own screens.
    final lockStore = InMemoryStore();
    final lockSession = IdentitySession(config: IdentityConfig.forApp(IdentityApp.client, issuer: 'https://idp.test/realms/zangar-dev'), store: lockStore, browser: _NoBrowser());
    final lock = AppLock(session: lockSession, store: lockStore, biometrics: FakeBiometrics()..result = BiometricResult.cancelled);
    await t.runAsync(() async {
      await seedSession(lockStore);
      await seedAppLock(lockStore);
      await lock.start();
    });
    await standalone(t, '38-security-biometrics', SecurityScreen(api: security), lock: lock);
    await standalone(t, '38-security-biometrics-dark', SecurityScreen(api: security), lock: lock, mode: ThemeMode.dark);
    await standalone(t, 'app-lock', AppLockScreen(lock: lock, onSignInAgain: () async {}));
    await standalone(t, 'app-lock-dark', AppLockScreen(lock: lock, onSignInAgain: () async {}), mode: ThemeMode.dark);
    await standalone(t, 'app-lock-offer', AppLockOfferScreen(lock: lock));
    await standalone(t, 'app-lock-offer-dark', AppLockOfferScreen(lock: lock), mode: ThemeMode.dark);
    final passkeys = FakePasskeys()
      ..keys.addAll([Passkey(id: 'a', label: 'iPhone 15 Pro', createdAt: DateTime(2026, 12, 12)), Passkey(id: 'b', label: 'Pixel 7', createdAt: DateTime(2026, 12, 5))]);
    await standalone(t, '39-passkeys', SecurityScreen(api: security, section: SecuritySection.passkeys), passkeys: passkeys);
    await standalone(t, '39-passkeys-dark', SecurityScreen(api: security, section: SecuritySection.passkeys), passkeys: passkeys, mode: ThemeMode.dark);
    await standalone(t, 'passkey-offer', PasskeyOfferScreen(passkeys: passkeys), passkeys: passkeys);
    await standalone(t, 'passkey-offer-dark', PasskeyOfferScreen(passkeys: passkeys), passkeys: passkeys, mode: ThemeMode.dark);
    await standalone(t, '40-devices', SecurityScreen(api: security, section: SecuritySection.devices));
    await standalone(
      t,
      '22-favorites',
      FavoritesScreen(
        api: FakeFavoritesApi(const [
          CatalogService(id: 'p1', title: 'Установка смесителя', description: 'Установка, замена и подключение смесителей', priceFromTenge: 6000, rating: 4.9, reviewCount: 328, favorite: true),
          CatalogService(id: 'p2', title: 'Монтаж освещения', description: 'Люстры, споты, бра', priceFromTenge: 5000, rating: 4.8, reviewCount: 192, favorite: true),
        ]),
      ),
    );
  });

  testWidgets('P9 review and estimate flows', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final orders = FakeOrdersApi([
      completedOrder('c1', price: 15000),
      FakeOrder(
        'e1',
        number: 'Z-784395',
        status: BookingStatus.inProgress,
        title: 'Замена розетки',
        master: 'Ерлан С.',
        street: 'ул. Абая, 102',
        events: ['create', 'assign', 'en_route', 'start'],
        estimateLines: const [
          EstimateLineData(id: 'l1', title: 'Розетка накладная', amount: 3500, status: 'proposed', note: null, extra: false),
          EstimateLineData(id: 'l2', title: 'Работа мастера', amount: 5000, status: 'proposed', note: null, extra: false),
        ],
      ),
    ]);
    await signedIn(t, FakeBackend(services: _svc)..homeData = _home(), openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c), orders: orders);
    phoneChrome(t);
    await pause(t);
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await t.tap(find.byKey(const Key('orders-tab-completed')));
    await pause(t);
    await t.tap(find.byKey(const Key('order-card-c1')));
    await pause(t);
    await t.scrollUntilVisible(find.byKey(const Key('history-rate')), 250, scrollable: find.byType(Scrollable).first);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -160));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('history-rate')));
    await pause(t);
    await t.tap(star(5));
    await pause(t);
    await shotOf(t, key, '10-review');
    await t.tap(find.byKey(const Key('checkout-back')));
    await pause(t);
    await t.pumpAndSettle();
    // A selected rating is an unsaved review. Leave it without submitting.
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    await t.tap(find.byKey(const Key('unsaved-leave')));
    await t.pumpAndSettle();
    // Back from the history to the orders list.
    await t.tap(find.byKey(const Key('checkout-back')));
    await pause(t);
    await t.tap(find.byKey(const Key('orders-tab-active')));
    await pause(t);
    await t.ensureVisible(find.byKey(const Key('order-card-e1')));
    await t.tap(find.byKey(const Key('order-card-e1')));
    await pause(t);
    await t.scrollUntilVisible(find.byKey(const Key('history-estimate')), 250, scrollable: find.byType(Scrollable).first);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -160));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('history-estimate')));
    await pause(t);
    await shotOf(t, key, '12-estimate');
  });

  testWidgets('P11 cancel and reschedule sheets (before)', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final orders = FakeOrdersApi([
      FakeOrder('p1', number: 'Z-784392', status: BookingStatus.pending, title: 'Установка смесителя', street: 'ул. Абая, 150', events: ['create']),
    ]);
    await signedIn(t, FakeBackend(services: _svc)..homeData = _home(), openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c), orders: orders);
    phoneChrome(t);
    await pause(t);
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await t.tap(find.byKey(const Key('order-card-p1')));
    await pause(t);
    await t.tap(find.byKey(const Key('history-manage')));
    await pause(t);
    await t.tap(find.byKey(const Key('manage-cancel')));
    await pause(t);
    await shotOf(t, key, '15-cancel');
    await t.tap(find.byKey(const Key('cancel-keep')));
    await pause(t);
    await t.tap(find.byKey(const Key('history-manage')));
    await pause(t);
    await t.tap(find.byKey(const Key('manage-reschedule')));
    await pause(t);
    await shotOf(t, key, '14-reschedule');
  });

  testWidgets('P12 work result and dispute pages', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final orders = FakeOrdersApi([
      FakeOrder(
        'w1',
        number: 'Z-784392',
        status: BookingStatus.completed,
        title: 'Установка смесителя',
        master: 'Ерлан С.',
        street: 'ул. Абая, 150',
        finalPrice: 18000,
        events: ['create', 'confirm', 'assign', 'accept', 'depart', 'arrive', 'start', 'complete'],
        photos: const [
          OrderPhotoRef(id: 'ph1', kind: 'before'),
          OrderPhotoRef(id: 'ph2', kind: 'after'),
          OrderPhotoRef(id: 'ph3', kind: 'after'),
        ],
      ),
    ]);
    await signedIn(t, FakeBackend(services: _svc)..homeData = _home(), openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c), orders: orders);
    phoneChrome(t);
    await pause(t);
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await t.tap(find.byKey(const Key('orders-tab-completed')));
    await pause(t);
    await t.tap(find.byKey(const Key('order-card-w1')));
    await pause(t);
    await t.scrollUntilVisible(find.byKey(const Key('history-work-result')), 250, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const Key('history-work-result')));
    await pause(t);
    await t.tap(find.byKey(const Key('work-agree')));
    await pause(t);
    await shotOf(t, key, '13-work-result');
    await t.tap(find.byKey(const Key('checkout-back')));
    await pause(t);
    await t.scrollUntilVisible(find.byKey(const Key('history-dispute')), 250, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const Key('history-dispute')));
    await pause(t);
    await shotOf(t, key, '16-dispute');
  });

  testWidgets('P13 dispute and support threads', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    final threads = FakeThreadsApi()
      ..seed(const DisputeThreadRef('d1', 'd1'), [
        ThreadMessage(
          id: 'm0',
          authorRole: 'consumer',
          body: 'Смеситель установлен, но протекает, вода капает под раковиной.',
          photos: [for (var i = 0; i < 5; i++) ThreadPhotoRef(id: 'cp$i', contentType: 'image/png', sizeBytes: 100, status: 'uploaded')],
          createdAt: DateTime(2026, 12, 12, 19, 10),
        ),
        ThreadMessage(
          id: 'm1',
          authorRole: 'consumer',
          body: 'Смеситель протекает, прикрепляю фото и видео.',
          photos: const [],
          createdAt: DateTime(2026, 12, 12, 19, 12),
        ),
        ThreadMessage(id: 'm1b', authorRole: 'pro', body: 'Понял. Готов приехать завтра и устранить проблему.', photos: const [], createdAt: DateTime(2026, 12, 12, 19, 35)),
        ThreadMessage(id: 'm2', authorRole: 'control', body: 'Спор принят. Мы рассмотрим его в течение 24 часов.', photos: const [], createdAt: DateTime(2026, 12, 12, 19, 40)),
      ]);
    final backend = FakeBackend(services: _svc)
      ..homeData = _home()
      ..disputeList.add(Dispute(id: 'd1', reason: DisputeReason.quality, description: 'Смеситель установлен, но протекает, вода капает под раковиной.', status: DisputeStatus.open));
    final orders = FakeOrdersApi([completedOrder('d1')..disputeOpen = true]);
    await signedIn(t, backend, openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c), orders: orders, threads: threads);
    phoneChrome(t);
    await pause(t);
    await t.tap(find.byKey(const Key('tab-requests')));
    await pause(t);
    await t.tap(find.byKey(const Key('orders-tab-completed')));
    await pause(t);
    await t.tap(find.byKey(const Key('order-card-d1')));
    await pause(t);
    await t.scrollUntilVisible(find.byKey(const Key('history-dispute-open')), 250, scrollable: find.byType(Scrollable).first);
    await t.tap(find.byKey(const Key('history-dispute-open')));
    await pause(t);
    await shotOf(t, key, '17-dispute');
    await t.tap(find.byKey(const Key('checkout-back')));
    await pause(t);
    await t.tap(find.byKey(const Key('checkout-back')));
    await pause(t);

    // Support thread (ref 44): seeded answered request + control replies.
    final supportApi = FakeSupport()
      ..stored.add(
        SupportRequest(id: 's1', category: SupportCategory.order, message: 'Добрый день! Оформил заказ №12345, но мастер до сих пор не назначен. Помогите, пожалуйста.', answered: true, createdAt: DateTime(2026, 12, 6, 14, 20), reply: 'Мастер назначен.', repliedAt: DateTime(2026, 12, 6, 16, 12)),
      );
    final supportThreads = FakeThreadsApi()
      ..seed(const SupportThreadRef('s1'), [
        ThreadMessage(id: 'sm1', authorRole: 'control', body: 'Здравствуйте! Спасибо за обращение. Мы уже проверяем ваш заказ и вернёмся с ответом в ближайшее время.', photos: const [], createdAt: DateTime(2026, 12, 6, 15, 5)),
        ThreadMessage(id: 'sm2', authorRole: 'control', body: 'Мастер назначен. Проверьте детали заказа в разделе «Заказы».', photos: const [], createdAt: DateTime(2026, 12, 6, 16, 12)),
      ]);
    final key2 = GlobalKey();
    await signedIn(
      t,
      FakeBackend(services: _svc)..homeData = _home(),
      openServices: false,
      wrap: (c) => RepaintBoundary(key: key2, child: c),
      support: SupportCenter(remote: supportApi),
      threads: supportThreads,
    );
    phoneChrome(t);
    await pause(t);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await t.tap(find.byKey(const Key('menu-support')));
    await pause(t);
    await t.tap(find.byKey(const Key('support-appeals')));
    await pause(t);
    // s1 is answered, so it is listed under the closed filter.
    await t.tap(find.byKey(const Key('appeals-filter-closed')));
    await pause(t);
    await t.tap(find.byKey(const Key('support-request-s1')));
    await pause(t);
    await shotOf(t, key2, '44-support-thread');
  });

  testWidgets('P14 edit profile', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    await signedIn(t, FakeBackend(services: _svc)..homeData = _home(), openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c));
    phoneChrome(t);
    await pause(t);
    await t.tap(find.byKey(const Key('tab-profile')));
    await pause(t);
    await t.tap(find.byKey(const Key('profile-card')));
    await pause(t);
    await t.enterText(find.byKey(const Key('profile-name')), 'Арсылан');
    await t.enterText(find.byKey(const Key('profile-surname')), 'Даткашов');
    await pause(t);
    await shotOf(t, key, '20-edit-profile');
  });

  testWidgets('P10 home offline state', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    // The offline screen covers the tab bar, so there is no signing in past it: captured signed out.
    await signedInGuest(t, key, homeError: Exception('offline'));
    await pause(t);
    await shotOf(t, key, '49-offline-home');
  });

}

/// Search double for the P5 capture: ref-31-like service rows (fixtures only, no photos).
class _ShotSearchApi implements SearchApi {
  static const _services = [
    CatalogService(id: 's1', title: 'Сантехнические работы', description: 'Установка, ремонт и замена сантехники', priceFromTenge: 5000, rating: 4.9, reviewCount: 2340),
    CatalogService(id: 's2', title: 'Установка унитаза', description: 'Монтаж и подключение унитаза', priceFromTenge: 15000, rating: 4.9, reviewCount: 815),
    CatalogService(id: 's3', title: 'Ремонт смесителя', description: 'Устранение протечек, замена деталей', priceFromTenge: 3000, rating: 4.8, reviewCount: 1120),
    CatalogService(id: 's4', title: 'Установка водонагревателя', description: 'Монтаж и подключение бойлера', priceFromTenge: 20000, rating: 4.9, reviewCount: 427),
  ];

  @override
  Future<CatalogServicePage> searchServices({required String lang, String? city, required String query, required String sort, required int page, int size = 20, int? minPrice, int? maxPrice, double? minRating}) async =>
      CatalogServicePage(city: city ?? 'almaty', total: 12, items: _services, hasMore: false);

  @override
  Future<MasterPage> searchMasters({required String lang, String? city, required String query, required int page, int size = 20}) async => MasterPage(city: city ?? 'almaty', total: 48, items: const [
        CatalogMaster(id: 'm1', name: 'Алмат С.', specialty: 'Сантехник', verified: true, rating: 4.9, reviewCount: 21),
      ], hasMore: false);

  @override
  Future<CompanyPage> searchCompanies({String? city, required String query, required int page, int size = 20}) async => CompanyPage(city: city ?? 'almaty', total: 6, items: const [
        CatalogCompany(id: 'c1', name: 'FixCo', city: 'almaty', serviceCount: 4, rating: 4.7, reviewCount: 30),
      ], hasMore: false);
}

/// Minimal payments double for the P8 captures (same shape as payments_test's fake).
class _FakePaymentsApi with OnlineModePayments implements PaymentsApi {
  final List<PaymentMethod> methodList = [
    PaymentMethod(id: 'm-kaspi', provider: 'mock', brand: 'Kaspi.kz', last4: '4587', isDefault: true),
    PaymentMethod(id: 'm-halyk', provider: 'mock', brand: 'Halyk Bank', last4: '1123', isDefault: false),
    PaymentMethod(id: 'm-card', provider: 'mock', brand: 'Банковская карта', last4: '0002', isDefault: false),
  ];
  PaymentIntent? stored;

  PaymentIntent _intent(String id, String status) => PaymentIntent(id: id, orderId: 'o1', orderNumber: 'Z-100043', status: status, amountTenge: 15000, refundedTenge: 0, provider: 'mock', currency: 'KZT', createdAt: '2026-12-12T10:00:00+05:00', mode: 'online');

  @override
  Future<PaymentIntent?> orderPayment(String orderId) async => stored;
  @override
  Future<PaymentIntent> createIntent(String orderId, String idempotencyKey) async => stored = _intent('intent-1', 'created');
  @override
  Future<PaymentIntent> confirm(String intentId, String? methodId) async => stored = _intent(intentId, 'succeeded');
  @override
  Future<PaymentIntent> cancel(String intentId) async => stored = _intent(intentId, 'cancelled');
  @override
  Future<List<PaymentIntent>> payments() async => [_intent('intent-0', 'succeeded'), _intent('intent-9', 'partially_refunded')];
  @override
  Future<List<PaymentMethod>> methods() async => methodList;
  @override
  Future<PaymentMethod> createMethod(String brand, String last4) async => PaymentMethod(id: 'm-new', provider: 'mock', brand: brand, last4: last4, isDefault: false);
  @override
  Future<void> deleteMethod(String methodId) async {}
}

class _Cities implements CitiesApi {
  @override
  Future<List<CityOption>> cities(String lang) async => const [CityOption(slug: 'almaty', name: 'Алматы'), CityOption(slug: 'astana', name: 'Астана'), CityOption(slug: 'shymkent', name: 'Шымкент'), CityOption(slug: 'karaganda', name: 'Караганда'), CityOption(slug: 'aktobe', name: 'Актобе'), CityOption(slug: 'pavlodar', name: 'Павлодар')];
  @override
  Future<void> setCity(String slug) async {}
}

Future<void> signedInGuest(WidgetTester t, GlobalKey key, {Exception? homeError}) async {
  t.view.physicalSize = shotLogical * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  phoneChrome(t);
  t.platformDispatcher.localesTestValue = [const Locale('ru')];
  addTearDown(t.platformDispatcher.clearLocalesTestValue);
  final h = Harness();
  final b = FakeBackend(services: _svc)
    ..homeData = _home()
    ..homeError = homeError;
  await t.pumpWidget(RepaintBoundary(key: key, child: ZangarApp(controller: h.controller, catalog: b, api: b, now: () => fixedNow, picker: FakePicker(), uploader: FakeUploader(), location: FakeLocation(), mapBuilder: FakeMapHandle().builder, orders: FakeOrdersApi(), ordersPoll: Duration.zero)));
  await h.controller.bootstrap();
  await t.pumpAndSettle();
}

class _NoBrowser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String callbackScheme) async => null;
}
