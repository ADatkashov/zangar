import 'package:zangar_client/account/account_widgets.dart' show AccountHeader;
import 'package:zangar_design/zangar_design.dart' show ZV31IconButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/booking/repository.dart' show NotConnectedBackend;
import 'package:zangar_client/catalog/catalog_repository.dart'
    show CatalogService;
import 'package:zangar_client/checkout/scope.dart' show CheckoutScope;
import 'package:zangar_client/favorites/favorites_screen.dart';
import 'package:zangar_client/home/home_controller.dart' show HomeController;
import 'package:zangar_client/home/home_models.dart';
import 'package:zangar_client/search/search_screen.dart' show SearchScreen;
import 'package:zangar_client/shell/address_book.dart' show AddressBook;
import 'package:zangar_client/shell/app_settings.dart' show AppSettings;
import 'package:zangar_client/shell/notification_center.dart'
    show AppNotification, NotificationCenter;
import 'package:zangar_client/shell/scope.dart' show ShellScope;
import 'package:zangar_client/shell/support_center.dart'
    show SupportCategory, SupportCenter, SupportRequest;
import 'package:zangar_client/shell/user_profile.dart' show UserProfile;
import 'package:zangar_client/booking/models.dart' show BookingStatus;
import 'package:zangar_client/ui/theme.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime;

import 'booking_test.dart' show FakeBackend, pause, signedIn;
import 'checkout_fakes.dart';
import 'favorites_test.dart' show FakeFavoritesApi;
import 'notifications_test.dart' show FakeNotifications;
import 'search_test.dart' show FakeSearchApi;
import 'support_test.dart' show FakeSupport;

/// Flutter's built-in accessibility guidelines (48dp tap targets, a label on every tappable node) on the shell,
/// search and favourites screens at a narrow 360x800 dp phone, light and dark. Every screen is checked and ALL
/// failures are reported together, so one failing screen does not hide the others.
const _phone = Size(360, 800);

Future<void> _check(
  WidgetTester t,
  String screen,
  List<String> failures,
) async {
  await t.pumpAndSettle();
  for (final g in [
    ('tap target', androidTapTargetGuideline),
    ('label', labeledTapTargetGuideline),
  ]) {
    final r = await g.$2.evaluate(t);
    if (!r.passed) failures.add('$screen / ${g.$1}: ${r.reason}');
  }
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.tap(find.byKey(Key(key)));
  await pause(t);
}

Future<void> _back(WidgetTester t) async {
  final account = find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton));
  if (account.evaluate().isEmpty) return _tap(t, 'checkout-back');
  await t.tap(account);
  await pause(t);
}

HomeData _home() => HomeData(
  city: const HomeCity(slug: 'almaty', name: 'Алматы'),
  unread: 1,
  banners: const [
    HomeBanner(
      id: 'b1',
      title: 'Домашние услуги',
      subtitle: 'Мастера и гарантия',
      cta: 'Заказать',
      action: BannerAction(type: 'catalog'),
    ),
  ],
  categories: const [
    HomeCategory(id: 'k1', title: 'Сантехника', icon: 'plumbing'),
    HomeCategory(id: 'k2', title: 'Электрика', icon: 'electrical'),
  ],
  popular: const [
    PopularService(
      id: 'p1',
      title: 'Установка смесителя',
      priceFromTenge: 6000,
      favorite: false,
    ),
  ],
);

void main() {
  for (final mode in [Brightness.light, Brightness.dark]) {
    testWidgets(
      'shell flow (${mode.name}) meets tap target and label guidelines',
      (t) async {
        final handle = t.ensureSemantics();
        t.platformDispatcher.platformBrightnessTestValue = mode;
        addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
        final now = CityTime.now();
        final center = NotificationCenter(
          remote: FakeNotifications([
            AppNotification(
              id: 1,
              bookingId: 'b1',
              serviceTitle: 'Установка смесителя',
              status: BookingStatus.completed,
              at: now,
              read: false,
              action: 'complete',
              orderNumber: 'Z-1',
            ),
            AppNotification(
              id: 2,
              bookingId: 'b2',
              serviceTitle: 'Монтаж освещения',
              status: BookingStatus.cancelled,
              at: now,
              read: true,
              action: 'cancel',
            ),
          ]),
        );
        final support = FakeSupport()
          ..stored.add(
            SupportRequest(
              id: 's1',
              category: SupportCategory.order,
              message: 'Вопрос по заказу',
              answered: true,
              createdAt: now,
              reply: 'Ответ',
              repliedAt: now,
            ),
          );
        await signedIn(
          t,
          FakeBackend(services: const [])..homeData = _home(),
          size: _phone,
          openServices: false,
          notifications: center,
          support: SupportCenter(remote: support),
        );
        final failures = <String>[];
        await _check(t, 'home', failures);
        await _tap(t, 'open-notifications');
        await _check(t, 'notifications', failures);
        await _back(t);
        for (final tab in ['catalog', 'requests']) {
          await _tap(t, 'tab-$tab');
          await _check(t, 'tab $tab', failures);
        }
        await _tap(t, 'tab-profile');
        await _check(t, 'profile', failures);
        await _tap(t, 'menu-addresses');
        await _check(t, 'addresses', failures);
        await _tap(t, 'add-address');
        await _check(t, 'add address', failures);
        await _back(t);
        await _back(t);
        await _tap(t, 'menu-support');
        await _check(t, 'support hub', failures);
        await _tap(t, 'support-create');
        await _check(t, 'support create', failures);
        await _back(t);
        await _tap(t, 'support-appeals');
        await _check(t, 'support appeals', failures);
        await _back(t);
        await _back(t);
        await _tap(t, 'profile-card');
        await _check(t, 'edit profile', failures);
        await _back(t);
        await _tap(t, 'menu-settings');
        await _check(t, 'settings', failures);
        await _tap(t, 'settings-language-row');
        await _check(t, 'language', failures);
        await _back(t);
        await _tap(t, 'settings-theme-row');
        await _check(t, 'theme', failures);
        await _back(t);
        await _back(t);
        await _tap(t, 'menu-settings');
        await _tap(t, 'settings-logout');
        await _check(t, 'logout dialog', failures);
        handle.dispose();
        expect(failures, isEmpty, reason: failures.join('\n'));
      },
    );

    testWidgets(
      'search and favorites (${mode.name}) meet tap target and label guidelines',
      (t) async {
        final handle = t.ensureSemantics();
        t.view.physicalSize = _phone * 2;
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        Widget app(Widget home) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: zangarLightTheme(),
          darkTheme: zangarDarkTheme(),
          themeMode: mode == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: home,
        );
        final failures = <String>[];
        await t.pumpWidget(
          app(
            ShellScope(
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
                child: SearchScreen(api: FakeSearchApi(), initialQuery: ''),
              ),
            ),
          ),
        );
        await _check(t, 'search services', failures);
        await _tap(t, 'search-tab-masters');
        await _check(t, 'search masters', failures);
        await _tap(t, 'search-tab-companies');
        await _check(t, 'search companies', failures);
        await t.pumpWidget(
          app(
            FavoritesScreen(
              api: FakeFavoritesApi(const [
                CatalogService(
                  id: 'a',
                  title: 'Сантехник',
                  description: 'Описание',
                  priceFromTenge: 5000,
                  rating: 4.8,
                  reviewCount: 12,
                  favorite: true,
                ),
                CatalogService(
                  id: 'b',
                  title: 'Электрик',
                  description: 'Описание',
                  priceFromTenge: 5000,
                  rating: 4.8,
                  reviewCount: 12,
                  favorite: true,
                ),
              ]),
            ),
          ),
        );
        await _check(t, 'favorites', failures);
        await t.pumpWidget(
          app(FavoritesScreen(api: FakeFavoritesApi(const []))),
        );
        await _check(t, 'favorites empty', failures);
        handle.dispose();
        expect(failures, isEmpty, reason: failures.join('\n'));
      },
    );
  }
}
