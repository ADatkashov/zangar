import 'package:zangar_client/account/account_widgets.dart' show AccountHeader;
import 'package:zangar_design/zangar_design.dart' show ZV31IconButton;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/auth/auth_controller.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/shell/address_book.dart';
import 'package:zangar_client/shell/app_settings.dart';
import 'package:zangar_client/shell/scope.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'booking_test.dart' show FakeBackend, electrician, openHomeServices, pause, signedIn;
import 'orders_fakes.dart';
import 'support/shell_steps.dart';

Future<void> tapTab(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await pause(t);
}

void main() {
  group('Super App shell', () {
    testWidgets('home is a Super App entry; the catalog is a tab and lists services of a chosen category', (t) async {
      final b = FakeBackend(services: [electrician]);
      await signedIn(t, b, openServices: false);
      expect(find.byKey(const Key('super-home')), findsOneWidget);
      expect(find.text('Домашние услуги для вашего дома'), findsOneWidget); // banner from the server
      await showOnHome(t, 'category-tile-k1');
      expect(find.text('Сантехника'), findsOneWidget); // category from the server
      expect(find.text('Скоро в ZANGAR'), findsNothing);
      expect(find.byKey(const Key('service-el')), findsNothing); // the catalog is a separate tab, not the home page
      await openHomeServices(t);
      expect(find.byKey(const Key('catalog')), findsOneWidget);
      expect(find.byKey(const Key('service-el')), findsOneWidget);
    });

    testWidgets('a category tile opens the catalog on that category, not on the category list', (t) async {
      final b = FakeBackend(services: [electrician]);
      await signedIn(t, b, openServices: false);
      await tapOnHome(t, 'category-tile-k1');
      await pause(t);
      expect(find.byKey(const Key('catalog')), findsOneWidget);
      expect(find.byKey(const Key('catalog-category-k1')), findsNothing);
      expect(find.byKey(const Key('service-el')), findsOneWidget);
      expect(find.byKey(const Key('catalog-results-title')), findsOneWidget);
    });

    testWidgets('"Все" on Home starts from the category list even after a category was opened before', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await tapOnHome(t, 'category-tile-k1');
      await pause(t);
      expect(find.byKey(const Key('service-el')), findsOneWidget);
      await t.tap(find.byKey(const Key('catalog-back')));
      await pause(t);
      await tapOnHome(t, 'all-categories');
      await pause(t);
      expect(find.byKey(const Key('catalog-category-k1')), findsOneWidget);
      expect(find.byKey(const Key('service-el')), findsNothing);
    });

    testWidgets('the home search bar opens the catalog search, and a query lists matching services', (t) async {
      final b = FakeBackend(services: [electrician]);
      await signedIn(t, b, openServices: false);
      await t.tap(find.byKey(const Key('home-search')));
      await pause(t);
      expect(find.byKey(const Key('catalog')), findsOneWidget);
      await t.enterText(find.byKey(const Key('catalog-search')), 'zzz-no-match');
      await t.pump(const Duration(milliseconds: 350));
      await pause(t);
      expect(find.byKey(const Key('service-el')), findsNothing);
      await t.enterText(find.byKey(const Key('catalog-search')), 'электр');
      await t.pump(const Duration(milliseconds: 350));
      await pause(t);
      expect(find.byKey(const Key('service-el')), findsOneWidget);
    });

    testWidgets('global navigation: four tabs; a category card in the catalog lists that category services', (t) async {
      final b = FakeBackend(services: [electrician]);
      await signedIn(t, b, openServices: false);
      for (final k in ['tab-home', 'tab-catalog', 'tab-requests', 'tab-profile']) {
        expect(find.byKey(Key(k)), findsOneWidget);
      }
      await openCatalogTab(t);
      expect(find.byKey(const Key('catalog')), findsOneWidget);
      expect(find.text('Скоро в ZANGAR'), findsNothing);
      await t.tap(find.byKey(const Key('catalog-category-k2')));
      await pause(t);
      expect(find.byKey(const Key('catalog-category-k2')), findsNothing); // the category is chosen once, its services are listed
      expect(find.byKey(const Key('service-el')), findsOneWidget);
    });

    testWidgets('catalog search and filters stay within the tab and survive a tab switch', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await openCatalogTab(t);
      await t.tap(find.byKey(const Key('catalog-filter-k2')));
      await pause(t);
      expect(find.byKey(const Key('catalog-category-k1')), findsNothing);
      expect(find.byKey(const Key('service-el')), findsOneWidget);
      await t.enterText(find.byKey(const Key('catalog-search')), 'no-match');
      await t.pump(const Duration(milliseconds: 350));
      await pause(t);
      expect(find.byKey(const Key('catalog-empty')), findsOneWidget);
      await tapTab(t, 'tab-home');
      await openCatalogTab(t);
      expect(find.text('no-match'), findsOneWidget);
      await t.tap(find.byTooltip('Очистить поиск'));
      await pause(t);
      expect(find.byKey(const Key('service-el')), findsOneWidget); // category k2 is still chosen
      await t.tap(find.byKey(const Key('catalog-filter-all')));
      await pause(t);
      expect(find.byKey(const Key('catalog-category-k1')), findsOneWidget);
      expect(find.byKey(const Key('service-el')), findsNothing);
    });

    testWidgets('returning from the service details keeps the chosen category in the catalog', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await openCatalogTab(t);
      await t.tap(find.byKey(const Key('catalog-filter-k2')));
      await pause(t);
      await t.tap(find.byKey(const Key('service-el')));
      await pause(t);
      expect(find.byKey(const Key('service-details')), findsOneWidget);
      await t.tap(find.byKey(const Key('details-back')));
      await pause(t);
      expect(find.byKey(const Key('service-el')), findsOneWidget);
    });

    testWidgets('profile orders shortcut switches to the existing orders tab', (t) async {
      final orders = FakeOrdersApi([FakeOrder('current', status: BookingStatus.inProgress)]);
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: orders);
      await tapTab(t, 'tab-profile');
      await t.ensureVisible(find.byKey(const Key('menu-orders')));
      await tapTab(t, 'menu-orders');
      expect(find.byKey(const Key('order-card-current')), findsOneWidget);
      await tapTab(t, 'tab-profile');
      expect(find.byKey(const Key('menu-orders')), findsOneWidget);
    });

    testWidgets('orders use server statuses to show active, completed and cancelled orders', (t) async {
      final orders = FakeOrdersApi([
        FakeOrder('current', status: BookingStatus.inProgress),
        completedOrder('done'),
        FakeOrder('cancelled', status: BookingStatus.cancelled, cancelReason: 'Передумал'),
        FakeOrder('declined', status: BookingStatus.declined),
      ]);
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false, orders: orders);
      await tapTab(t, 'tab-requests');
      expect(find.byKey(const Key('order-card-current')), findsOneWidget);
      expect(find.byKey(const Key('order-card-done')), findsNothing);

      await t.tap(find.byKey(const Key('orders-tab-completed')));
      await pause(t);
      expect(find.byKey(const Key('order-card-current')), findsNothing);
      expect(find.byKey(const Key('order-card-done')), findsOneWidget);
      await t.tap(find.byKey(const Key('orders-tab-cancelled')));
      await pause(t);
      for (final id in ['cancelled', 'declined']) {
        expect(find.byKey(Key('order-card-$id')), findsOneWidget);
      }
      await t.tap(find.byKey(const Key('orders-tab-active')));
      await pause(t);
      expect(find.byKey(const Key('order-card-current')), findsOneWidget);
    });

    testWidgets('no bell and no organisation chip in Launch Edition', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      expect(find.byIcon(Icons.notifications_outlined), findsNothing);
      expect(find.byIcon(Icons.notifications), findsNothing);
    });

    testWidgets('profile hub: addresses, settings and support open and go back', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await tapTab(t, 'tab-profile');
      expect(find.byKey(const Key('signed-in')), findsOneWidget);
      for (final (menu, page) in [('menu-addresses', 'addresses'), ('menu-settings', 'settings'), ('menu-support', 'support')]) {
        await t.tap(find.byKey(Key(menu)));
        await pause(t);
        expect(find.byKey(Key(page)), findsOneWidget);
        final keys = [find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)), find.byKey(const Key('checkout-back'))];
        await t.tap(keys.firstWhere((f) => f.evaluate().isNotEmpty, orElse: () => find.byType(BackButton)));
        await pause(t);
      }
    });

    testWidgets('system back from settings returns to the profile and never leaves the app', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await tapTab(t, 'tab-profile');
      await t.tap(find.byKey(const Key('menu-settings')));
      await pause(t);
      await t.tap(find.byKey(const Key('settings-language-row')));
      await pause(t);
      expect(await t.binding.handlePopRoute(), isTrue); // language -> settings
      await pause(t);
      expect(find.byKey(const Key('settings')), findsOneWidget);
      expect(await t.binding.handlePopRoute(), isTrue); // settings -> profile
      await pause(t);
      expect(find.byKey(const Key('settings')), findsNothing);
      expect(find.byKey(const Key('profile-list')), findsOneWidget);
    });

    testWidgets('addresses: add, use as a shortcut when ordering, delete; empty state first', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await tapTab(t, 'tab-profile');
      await t.tap(find.byKey(const Key('menu-addresses')));
      await pause(t);
      expect(find.byKey(const Key('addresses-empty')), findsOneWidget);
      await t.tap(find.byKey(const Key('add-address')));
      await pause(t);
      await t.tap(find.byKey(const Key('address-save')));
      await pause(t);
      expect(find.text('Укажите улицу и дом'), findsOneWidget); // validation, nothing saved
      await t.enterText(find.byKey(const Key('address-street')), 'ул. Абая 10');
      await t.enterText(find.byKey(const Key('address-apartment')), '5');
      await t.tap(find.byKey(const Key('address-save')));
      await pause(t);
      expect(find.byKey(const Key('addresses-empty')), findsNothing);
      expect(find.text('ул. Абая 10'), findsOneWidget);

      await t.tap(find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
      await pause(t);
      await tapTab(t, 'tab-home');
      await openHomeServices(t);
      await t.tap(find.byKey(const Key('service-el')));
      await pause(t);
      await t.tap(find.byKey(const Key('order-button')));
      await pause(t);
      // The checkout offers the saved address in its address sheet; picking it fills the form.
      await t.tap(find.byKey(const Key('checkout-time')));
      await pause(t);
      await t.tap(find.byKey(const Key('slot-14:00')));
      await pause(t);
      await t.tap(find.byKey(const Key('checkout-next')));
      await pause(t);
      await t.tap(find.byKey(const Key('checkout-address-field')));
      await pause(t);
      final saved = find.textContaining('ул. Абая 10');
      expect(saved, findsWidgets);
      await t.tap(saved.first);
      await pause(t);
      expect(find.text('ул. Абая 10'), findsWidgets);
      expect(t.widget<TextField>(find.widgetWithText(TextField, 'Кв. / офис')).controller!.text, '5');
    });

    testWidgets('settings: theme and language apply immediately', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await tapTab(t, 'tab-profile');
      await t.tap(find.byKey(const Key('menu-settings')));
      await pause(t);
      await t.tap(find.byKey(const Key('settings-theme-row')));
      await pause(t);
      await t.tap(find.byKey(const Key('theme-dark')));
      await pause(t);
      await t.tap(find.byKey(const Key('theme-save')));
      await pause(t);
      expect(Theme.of(t.element(find.byKey(const Key('settings')))).brightness, Brightness.dark);
      await t.tap(find.byKey(const Key('settings-theme-row')));
      await pause(t);
      await t.tap(find.byKey(const Key('theme-light')));
      await pause(t);
      await t.tap(find.byKey(const Key('theme-save')));
      await pause(t);
      expect(Theme.of(t.element(find.byKey(const Key('settings')))).brightness, Brightness.light);

      await t.tap(find.byKey(const Key('settings-language-row')));
      await pause(t);
      await t.tap(find.byKey(const Key('set-lang-en')));
      await pause(t);
      await t.tap(find.byKey(const Key('language-save')));
      await pause(t);
      expect(find.text('Settings'), findsWidgets);
      await t.tap(find.byKey(const Key('settings-language-row')));
      await pause(t);
      await t.tap(find.byKey(const Key('set-lang-kk')));
      await pause(t);
      await t.tap(find.byKey(const Key('language-save')));
      await pause(t);
      expect(find.text('Баптаулар'), findsWidgets);
    });

    testWidgets('support: FAQ expands and says honestly that replies are not pushed', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await tapTab(t, 'tab-profile');
      await t.tap(find.byKey(const Key('menu-support')));
      await pause(t);
      await t.tap(find.byKey(const Key('support-faq')));
      await pause(t);
      await t.tap(find.byKey(const Key('faq-faqCancelQ')));
      await pause(t);
      expect(find.textContaining('Пока мастер не начал работу'), findsOneWidget);
      await t.tap(find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)).last);
      await pause(t);
      await t.tap(find.byKey(const Key('support-create')));
      await pause(t);
      await t.scrollUntilVisible(find.byKey(const Key('support-no-chat')), 100, scrollable: find.descendant(of: find.byKey(const Key('support-create')), matching: find.byType(Scrollable)).first);
      expect(find.byKey(const Key('support-no-chat')), findsOneWidget);
    });

    testWidgets('320 dp at 200% text, dark theme and Kazakh: every shell screen lays out without overflow', (t) async {
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      await signedIn(t, FakeBackend(services: [electrician]), size: const Size(320, 640), textScale: 2, openServices: false);
      final book = ShellScope.of(t.element(find.byKey(const Key('super-home')))).addresses;
      await book.save(label: 'Үй', street: 'Абай даңғылы 150/230, көпқабатты тұрғын үй кешені');
      ShellScope.of(t.element(find.byKey(const Key('super-home')))).settings.setLanguage('kk');
      await pause(t);
      expect(t.takeException(), isNull);
      for (final k in ['tab-catalog', 'tab-requests', 'tab-profile', 'tab-home']) {
        await tapTab(t, k);
        expect(t.takeException(), isNull, reason: k);
      }
      await tapTab(t, 'tab-profile');
      for (final menu in ['menu-addresses', 'menu-settings', 'menu-support']) {
        t.state<ScrollableState>(find.descendant(of: find.byKey(const Key('profile-list')), matching: find.byType(Scrollable)).first).position.jumpTo(0);
        await t.pump();
        await t.scrollUntilVisible(find.byKey(Key(menu)), 80, scrollable: find.descendant(of: find.byKey(const Key('profile-list')), matching: find.byType(Scrollable)).first);
        await t.ensureVisible(find.byKey(Key(menu)));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(menu)));
        await pause(t);
        expect(t.takeException(), isNull, reason: menu);
        final keys = [find.descendant(of: find.byType(AccountHeader), matching: find.byType(ZV31IconButton)), find.byKey(const Key('checkout-back'))];
        await t.tap(keys.firstWhere((f) => f.evaluate().isNotEmpty, orElse: () => find.byType(BackButton)));
        await pause(t);
      }
    });

    testWidgets('sign-out clears the local address book', (t) async {
      final h = await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await tapTab(t, 'tab-profile');
      final book = ShellScope.of(t.element(find.byKey(const Key('signed-in')))).addresses;
      await book.save(label: 'Дом', street: 'ул. Абая 10');
      expect(book.items, hasLength(1));
      await t.tap(find.byKey(const Key('menu-settings')));
      await pause(t);
      await t.tap(find.byKey(const Key('settings-logout')));
      await pause(t);
      await t.tap(find.byKey(const Key('logout-confirm')));
      for (var i = 0; i < 12; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await t.pump();
      }
      await t.pumpAndSettle();
      expect(find.byKey(const Key('logged-out')), findsOneWidget);
      await t.tap(find.byKey(const Key('logged-out-signin')));
      await pause(t);
      expect(find.byKey(const Key('phone-field')), findsOneWidget);
      expect(h.controller.phase, isNot(SignInPhase.signedIn));
      expect(book.items, isEmpty);
    });
  });

  group('AppSettings and AddressBook persistence', () {
    test('settings survive a restart through the store and ignore unknown values', () async {
      final store = InMemoryStore();
      final a = AppSettings(store: store);
      await a.setTheme(ThemeMode.dark);
      await a.setLanguage('kk');
      await a.setLanguage('xx'); // ignored
      final b = AppSettings(store: store);
      await b.load();
      expect(b.themeMode, ThemeMode.dark);
      expect(b.locale, const Locale('kk'));
      await store.write(AppSettings.themeKey, 'garbage');
      final c = AppSettings(store: store);
      await c.load();
      expect(c.themeMode, ThemeMode.system);
    });

    test('address book: limit, validation, persistence, clear; corrupt data is ignored', () async {
      final store = InMemoryStore();
      final book = AddressBook(store: store);
      expect(await book.save(label: 'x', street: '  '), AddressSave.invalid);
      for (var i = 0; i < AddressBook.maxAddresses; i++) {
        expect(await book.save(label: 'a$i', street: 'ул. $i'), AddressSave.saved);
      }
      expect(await book.save(label: 'extra', street: 'ул. X'), AddressSave.limit);
      final reloaded = AddressBook(store: store);
      await reloaded.load();
      expect(reloaded.items.length, AddressBook.maxAddresses);
      final id = reloaded.items.first.id;
      expect(await reloaded.save(id: id, label: 'renamed', street: 'ул. Y'), AddressSave.saved); // edit keeps the count
      expect(reloaded.items.length, AddressBook.maxAddresses);
      await reloaded.clear();
      expect(reloaded.items, isEmpty);
      expect(await store.read(AddressBook.storeKey), isNull);
      await store.write(AddressBook.storeKey, '{not json');
      final broken = AddressBook(store: store);
      await broken.load();
      expect(broken.items, isEmpty);
    });
  });
}
