import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/app.dart';
import 'package:zangar_client/auth/auth_guard.dart';
import 'package:zangar_client/booking/models.dart';
import 'package:zangar_client/legal/registration_screen.dart';
import 'package:zangar_client/shell/address_book.dart';
import 'package:zangar_client/shell/address_form_screen.dart';
import 'package:zangar_client/shell/city_api.dart';
import 'package:zangar_client/shell/city_picker_screen.dart';
import 'package:zangar_client/shell/logged_out_screen.dart';
import 'package:zangar_client/shell/splash_screen.dart';
import 'package:zangar_client/shell/user_profile.dart';
import 'package:zangar_client/shell/welcome_screen.dart';
import 'package:zangar_client/ui/async_view.dart';
import 'package:zangar_client/ui/client_theme.dart';

import 'booking_test.dart' show FakeBackend, pause, signedIn;
import 'support.dart';
import 'support/fake_account.dart';
import 'support/shot.dart';

/// Opt-in captures of the V3.1 entry screens on the 390x844 canvas of the Figma frames.
class _Cities implements CitiesApi {
  @override
  Future<List<CityOption>> cities(String lang) async => const [
        CityOption(slug: 'almaty', name: 'Алматы'),
        CityOption(slug: 'astana', name: 'Астана'),
        CityOption(slug: 'shymkent', name: 'Шымкент'),
      ];
  @override
  Future<void> setCity(String slug) async {}
}

class _Name implements ProfileApi {
  @override
  Future<ProfileName> getName() async => (displayName: null, surname: null);
  @override
  Future<ProfileName> putName(String displayName, String? surname) async => (displayName: displayName, surname: surname);
}

const _size = Size(390, 844);

void _canvas(WidgetTester t) {
  t.view.physicalSize = _size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  phoneChrome(t);
  _theme(t);
}

/// Dark captures switch before the first pump, so that routes and sheets are opened in the dark theme.
void _theme(WidgetTester t) {
  if (Platform.environment['ZANGAR_DARK'] != '1') return;
  t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
  addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
}

Widget _app(GlobalKey key, Widget home) {
  return RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: clientTheme(Brightness.light),
      darkTheme: clientTheme(Brightness.dark),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
}

Future<void> _still(WidgetTester t, GlobalKey key, String name) async {
  await t.pump(const Duration(milliseconds: 600));
  await shotOf(t, key, name, settle: false);
}

void main() {
  testWidgets('captures: standalone entry screens', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    _canvas(t);
    final pages = <String, Widget>{
      'welcome': WelcomeScreen(onDone: () {}, onSignIn: () {}),
      'splash': const SplashScreen(),
      'logged-out': LoggedOutScreen(onSignIn: () {}, onContinueAsGuest: () {}),
      'city': CityPickerScreen(api: _Cities(), lang: 'ru', currentSlug: 'almaty'),
      'state-error': Scaffold(body: SafeArea(child: AsyncList<int>(load: () async => throw StateError('x'), builder: (_, _) => const SizedBox(), emptyTitle: '', emptyBody: ''))),
      'state-not-connected': Scaffold(body: SafeArea(child: AsyncList<int>(load: () async => throw const ContractUnavailable('x'), builder: (_, _) => const SizedBox(), emptyTitle: '', emptyBody: ''))),
      'state-empty': Scaffold(body: SafeArea(child: AsyncList<int>(load: () async => const [], builder: (_, _) => const SizedBox(), emptyTitle: 'Пока пусто', emptyBody: 'Здесь появятся ваши записи'))),
    };
    for (final MapEntry(key: name, value: page) in pages.entries) {
      final key = GlobalKey();
      await t.pumpWidget(_app(key, page));
      await t.pump();
      if (name == 'welcome') {
        await t.runAsync(() => precacheImage(const AssetImage('assets/welcome/home.jpg'), key.currentContext!));
        await t.pump();
      }
      await _still(t, key, name);
    }
  });

  testWidgets('captures: sign-in', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    _canvas(t);
    final key = GlobalKey();
    final h = Harness();
    t.platformDispatcher.localesTestValue = [const Locale('ru')];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    Future<void> settle() async {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await t.pumpAndSettle();
    }

    await t.pumpWidget(RepaintBoundary(key: key, child: ZangarApp(controller: h.controller)));
    await h.controller.bootstrap();
    await t.pumpAndSettle();
    final context = t.element(find.byKey(const Key('tab-home')));
    AuthGuard.require(context, reasonKey: 'authGuardOrder', action: () {});
    await t.pumpAndSettle();
    await shotOf(t, key, 'gate-sheet');
    await t.tap(find.byKey(const Key('auth-guard-login')));
    await t.pumpAndSettle();
    await shotOf(t, key, 'phone');
    await t.enterText(find.byKey(const Key('phone-field')), '8 701 999 00 01');
    await t.pump();
    await shotOf(t, key, 'phone-filled');
    await t.tap(find.byKey(const Key('sign-in')));
    await settle();
    await shotOf(t, key, 'code-empty');
    await t.enterText(find.byKey(const Key('code-field')), '000000');
    await t.pump();
    await shotOf(t, key, 'code-filled');
    await t.ensureVisible(find.byKey(const Key('confirm')));
    await t.tap(find.byKey(const Key('confirm')));
    await settle();
    await shotOf(t, key, 'code-error');
  });

  testWidgets('captures: registration and address form', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    final key = GlobalKey();
    _theme(t);
    await signedIn(t, FakeBackend(), size: _size, openServices: false, wrap: (c) => RepaintBoundary(key: key, child: c));
    phoneChrome(t);
    final nav = Navigator.of(t.element(find.byKey(const Key('tab-home'))));
    Future<void> shot(Widget page, String name) async {
      nav.push(MaterialPageRoute<void>(builder: (_) => page));
      await pause(t);
      await shotOf(t, key, name);
      nav.pop();
      await pause(t);
    }

    await shot(RegistrationScreen(profile: UserProfile(remote: _Name(), account: FakeAccount())), 'registration');
    await shot(AddressFormScreen(book: AddressBook()), 'address-form');
    await shot(AddressFormScreen(book: AddressBook(), existing: const SavedAddress(id: '1', label: 'Дом', street: 'ул. Абая, 24', apartment: '18', entrance: '2', floor: '5')), 'address-edit');
  });

  testWidgets('the address form opens the map in place and keeps the street field', (t) async {
    await signedIn(t, FakeBackend(), size: _size, openServices: false);
    Navigator.of(t.element(find.byKey(const Key('tab-home')))).push(MaterialPageRoute<void>(builder: (_) => AddressFormScreen(book: AddressBook())));
    await pause(t);
    expect(find.byKey(const Key('address-map-search')), findsNothing);
    await t.ensureVisible(find.byKey(const Key('address-map-open')));
    await t.tap(find.byKey(const Key('address-map-open')));
    await pause(t);
    expect(find.byKey(const Key('address-map-search')), findsOneWidget);
    expect(find.byKey(const Key('address-street')), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
