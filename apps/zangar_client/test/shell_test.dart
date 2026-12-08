import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/auth/auth_controller.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/shell/address_book.dart';
import 'package:zangar_client/shell/app_settings.dart';
import 'package:zangar_client/shell/profile_tab.dart';
import 'package:zangar_client/shell/scope.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'booking_test.dart' show FakeBackend, electrician, openHomeServices, pause, signedIn;

Future<void> tapTab(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await pause(t);
}

void main() {
  group('Super App shell', () {
    testWidgets('home is a Super App entry; Home Services opens as a separate service with the catalog', (t) async {
      final b = FakeBackend(services: [electrician]);
      await signedIn(t, b, openServices: false);
      expect(find.byKey(const Key('super-home')), findsOneWidget);
      expect(find.text('Домашние услуги'), findsWidgets);
      expect(find.text('Скоро в ZANGAR'), findsNothing);
      expect(find.byKey(const Key('service-el')), findsNothing); // the catalog is inside Home Services, not on the home page
      await openHomeServices(t);
      expect(find.byKey(const Key('home-services')), findsOneWidget);
      expect(find.byKey(const Key('service-el')), findsOneWidget);
    });

    testWidgets('home refreshes orders after returning from Home Services', (t) async {
      final b = FakeBackend(services: [electrician]);
      await signedIn(t, b, openServices: false);
      expect(find.byKey(const Key('home-order-r1')), findsNothing);
      await openHomeServices(t);
      await b.submit(BookingDraft(
        service: electrician,
        slot: DateTime(2026, 12, 8, 14),
        street: 'Толе би',
      ));
      await t.tap(find.byType(BackButton));
      await pause(t);
      final order = find.byKey(const Key('home-order-r1'));
      final scrollable = find.descendant(
        of: find.byKey(const Key('super-home')),
        matching: find.byType(Scrollable),
      ).first;
      await t.scrollUntilVisible(order, 100, scrollable: scrollable);
      expect(order, findsOneWidget);
    });

    testWidgets('home search opens Home Services with the query applied', (t) async {
      final b = FakeBackend(services: [electrician]);
      await signedIn(t, b, openServices: false);
      await t.enterText(find.byKey(const Key('home-search')), 'zzz-no-match');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await pause(t);
      expect(find.byKey(const Key('home-services')), findsOneWidget);
      expect(find.byKey(const Key('service-el')), findsNothing);
      await t.enterText(find.byKey(const Key('search')), 'электр');
      await pause(t);
      expect(find.byKey(const Key('service-el')), findsOneWidget);
    });

    testWidgets('global navigation: four tabs, the catalog tab opens Home Services, only released services are visible', (t) async {
      final b = FakeBackend(services: [electrician]);
      await signedIn(t, b, openServices: false);
      for (final k in ['tab-home', 'tab-catalog', 'tab-requests', 'tab-profile']) {
        expect(find.byKey(Key(k)), findsOneWidget);
      }
      await tapTab(t, 'tab-catalog');
      expect(find.byKey(const Key('catalog')), findsOneWidget);
      expect(find.text('Скоро в ZANGAR'), findsNothing);
      await t.tap(find.byKey(const Key('catalog-home-services')));
      await pause(t);
      expect(find.byKey(const Key('service-el')), findsOneWidget);
    });

    testWidgets('catalog search opens the real Home Services search', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await tapTab(t, 'tab-catalog');
      expect(find.byKey(const Key('open-notifications')), findsOneWidget);
      await t.enterText(find.byKey(const Key('catalog-search')), 'no-match');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await pause(t);
      expect(find.byKey(const Key('home-services')), findsOneWidget);
      expect(find.byKey(const Key('service-el')), findsNothing);
    });

    testWidgets('orders use server statuses to show active and historical bookings', (t) async {
      final draft = BookingDraft(service: electrician, slot: DateTime(2026, 12, 7, 14), street: 'Толе би');
      final b = FakeBackend(services: [electrician])
        ..orders = [
          BookingRequest(id: 'current', draft: draft, status: BookingStatus.inProgress),
          BookingRequest(id: 'done', draft: draft, status: BookingStatus.completed),
          BookingRequest(id: 'cancelled', draft: draft, status: BookingStatus.cancelled),
          BookingRequest(id: 'declined', draft: draft, status: BookingStatus.declined),
        ];
      await signedIn(t, b, openServices: false);
      await tapTab(t, 'tab-requests');
      expect(find.byKey(const Key('open-notifications')), findsOneWidget);
      expect(find.byKey(const Key('request-current')), findsOneWidget);
      expect(find.byKey(const Key('request-done')), findsNothing);

      await t.tap(find.byKey(const Key('orders-history')));
      await pause(t);
      expect(find.byKey(const Key('request-current')), findsNothing);
      for (final id in ['done', 'cancelled', 'declined']) {
        expect(find.byKey(Key('request-$id')), findsOneWidget);
      }
      await t.tap(find.byKey(const Key('orders-active')));
      await pause(t);
      expect(find.byKey(const Key('request-current')), findsOneWidget);

      await t.tap(find.byKey(const Key('request-current')));
      await pause(t);
      b.orders = [BookingRequest(id: 'current', draft: draft, status: BookingStatus.completed)];
      await t.tap(find.byType(BackButton));
      await pause(t);
      expect(find.byKey(const Key('orders-filter-empty')), findsOneWidget);
      await t.tap(find.byKey(const Key('orders-history')));
      await pause(t);
      expect(find.byKey(const Key('request-current')), findsOneWidget);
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
        await t.tap(find.byType(BackButton));
        await pause(t);
      }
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
      await t.enterText(find.byKey(const Key('address-label')), 'Дом');
      await t.enterText(find.byKey(const Key('address-street')), 'ул. Абая 10');
      await t.enterText(find.byKey(const Key('address-apartment')), '5');
      await t.tap(find.byKey(const Key('address-save')));
      await pause(t);
      expect(find.byKey(const Key('addresses-empty')), findsNothing);
      expect(find.text('Дом'), findsOneWidget);

      await t.tap(find.byType(BackButton));
      await pause(t);
      await tapTab(t, 'tab-home');
      await openHomeServices(t);
      await t.tap(find.byKey(const Key('service-el')));
      await pause(t);
      await t.tap(find.byKey(const Key('pick-date')));
      await pause(t);
      final chip = find.widgetWithText(ActionChip, 'Дом');
      expect(chip, findsOneWidget);
      await t.ensureVisible(chip);
      await t.tap(chip);
      await t.pump();
      expect(t.widget<TextField>(find.byKey(const Key('street'))).controller!.text, 'ул. Абая 10');
      expect(t.widget<TextField>(find.byKey(const Key('apartment'))).controller!.text, '5');
    });

    testWidgets('settings: theme and language apply immediately', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await tapTab(t, 'tab-profile');
      await t.tap(find.byKey(const Key('menu-settings')));
      await pause(t);
      await t.tap(find.byKey(const Key('theme-dark')));
      await pause(t);
      expect(Theme.of(t.element(find.byKey(const Key('settings')))).brightness, Brightness.dark);
      await t.tap(find.byKey(const Key('theme-light')));
      await pause(t);
      expect(Theme.of(t.element(find.byKey(const Key('settings')))).brightness, Brightness.light);

      await t.tap(find.byKey(const Key('set-lang-en')));
      await pause(t);
      expect(find.text('Settings'), findsWidgets);
      await t.tap(find.byKey(const Key('set-lang-kk')));
      await pause(t);
      expect(find.text('Баптаулар'), findsWidgets);
    });

    testWidgets('support: FAQ expands and says honestly that replies are not pushed', (t) async {
      await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await tapTab(t, 'tab-profile');
      await t.tap(find.byKey(const Key('menu-support')));
      await pause(t);
      await t.tap(find.byKey(const Key('faq-faqCancelQ')));
      await pause(t);
      expect(find.textContaining('Пока мастер не начал работу'), findsOneWidget);
      await t.scrollUntilVisible(find.byKey(const Key('support-no-chat')), 100, scrollable: find.descendant(of: find.byKey(const Key('support')), matching: find.byType(Scrollable)).first);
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
        await t.scrollUntilVisible(find.byKey(Key(menu)), 80, scrollable: find.descendant(of: find.byType(ProfileTab), matching: find.byType(Scrollable)).first);
        await t.ensureVisible(find.byKey(Key(menu)));
        await t.pumpAndSettle();
        await t.tap(find.byKey(Key(menu)));
        await pause(t);
        expect(t.takeException(), isNull, reason: menu);
        await t.tap(find.byType(BackButton));
        await pause(t);
      }
    });

    testWidgets('sign-out clears the local address book', (t) async {
      final h = await signedIn(t, FakeBackend(services: [electrician]), openServices: false);
      await tapTab(t, 'tab-profile');
      final book = ShellScope.of(t.element(find.byKey(const Key('signed-in')))).addresses;
      await book.save(label: 'Дом', street: 'ул. Абая 10');
      expect(book.items, hasLength(1));
      await t.tap(find.byKey(const Key('logout')));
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
