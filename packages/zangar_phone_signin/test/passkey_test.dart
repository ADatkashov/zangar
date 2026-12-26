import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

class FakePasskeys implements Passkeys {
  bool canHold = true;
  bool offer = true;
  int offered = 0;
  List<Passkey> keys = [];
  PasskeyRegistration next = PasskeyRegistration.registered;
  Object? listError;
  Object? removeError;
  final ended = StreamController<void>.broadcast();

  @override
  Future<bool> supported() async => canHold;
  @override
  Future<List<Passkey>> list() async => listError != null ? throw listError! : List.of(keys);
  @override
  Future<PasskeyRegistration> add() async {
    if (next == PasskeyRegistration.registered) keys.add(Passkey(id: 'k${keys.length}', label: 'Pixel 7', createdAt: DateTime(2026, 12, 26)));
    return next;
  }

  bool confirmed = true;
  @override
  Future<bool> remove(String id) async {
    if (removeError != null) throw removeError!;
    if (confirmed) keys.removeWhere((k) => k.id == id);
    return confirmed;
  }
  @override
  Future<bool> shouldOffer() async => offer && offered == 0;
  @override
  Future<void> markOffered() async => offered++;
  @override
  Stream<void> get signedOut => ended.stream;
}

Widget app(Widget home, {GlobalKey<NavigatorState>? nav, Locale locale = const Locale('en'), Brightness brightness = Brightness.light}) => MaterialApp(
      navigatorKey: nav,
      theme: brightness == Brightness.light ? zangarLightTheme() : zangarDarkTheme(),
      locale: locale,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: const [DefaultWidgetsLocalizations.delegate, DefaultMaterialLocalizations.delegate, _AnyLocale(), _AnyCupertino()],
      home: home,
    );

/// Stands in for the generated delegates: accepts kk and ru in tests.
class _AnyLocale extends LocalizationsDelegate<MaterialLocalizations> {
  const _AnyLocale();
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<MaterialLocalizations> load(Locale locale) => DefaultMaterialLocalizations.delegate.load(const Locale('en'));
  @override
  bool shouldReload(_AnyLocale old) => false;
}

class _AnyCupertino extends LocalizationsDelegate<CupertinoLocalizations> {
  const _AnyCupertino();
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<CupertinoLocalizations> load(Locale locale) => DefaultCupertinoLocalizations.delegate.load(const Locale('en'));
  @override
  bool shouldReload(_AnyCupertino old) => false;
}

void main() {
  testWidgets('the offer: shown once, skip closes it, setup confirms success', (t) async {
    final nav = GlobalKey<NavigatorState>();
    final p = FakePasskeys();
    await t.pumpWidget(app(const Scaffold(body: Text('home')), nav: nav));
    await maybeOfferPasskey(p, nav);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('passkey-offer')), findsOneWidget);
    await t.tap(find.byKey(const Key('passkey-offer-skip')));
    await t.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    await maybeOfferPasskey(p, nav);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('passkey-offer')), findsNothing);

    p.offered = 0;
    await maybeOfferPasskey(p, nav);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('passkey-offer-setup')));
    await t.pumpAndSettle();
    expect(find.text('Passkey is ready'), findsOneWidget);
    await t.tap(find.byKey(const Key('passkey-offer-done')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('passkey-offer')), findsNothing);
  });

  testWidgets('no offer on a device without a lock; cancel and failure keep the offer and say why', (t) async {
    final nav = GlobalKey<NavigatorState>();
    final p = FakePasskeys()..canHold = false;
    await t.pumpWidget(app(const Scaffold(), nav: nav));
    await maybeOfferPasskey(p, nav);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('passkey-offer')), findsNothing);
    expect(p.offered, 0);

    p
      ..canHold = true
      ..next = PasskeyRegistration.cancelled;
    await maybeOfferPasskey(p, nav);
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('passkey-offer-setup')));
    await t.pumpAndSettle();
    expect(find.text('Setup was cancelled'), findsOneWidget);
    p.next = PasskeyRegistration.failed;
    await t.tap(find.byKey(const Key('passkey-offer-setup')));
    await t.pumpAndSettle();
    expect(find.textContaining('SMS sign-in keeps working'), findsOneWidget);
    p.ended.add(null); // signed out while open
    await t.pumpAndSettle();
    expect(find.byKey(const Key('passkey-offer')), findsNothing);
  });

  testWidgets('manage: empty, add, confirm removal, failed removal', (t) async {
    final p = FakePasskeys();
    await t.pumpWidget(app(Scaffold(body: PasskeysView(passkeys: p))));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('passkey-none')), findsOneWidget);
    await t.tap(find.byKey(const Key('passkey-add')));
    await t.pumpAndSettle();
    expect(find.text('Pixel 7'), findsOneWidget);
    expect(find.text('Added 26.12.2026'), findsOneWidget);

    await t.tap(find.byKey(const Key('passkey-remove-k0')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('passkey-remove-cancel')));
    await t.pumpAndSettle();
    expect(p.keys, hasLength(1));

    p.removeError = PasskeyException(PasskeyFailure.network);
    await t.tap(find.byKey(const Key('passkey-remove-k0')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('passkey-remove-confirm')));
    await t.pumpAndSettle();
    expect(find.textContaining('was not removed'), findsOneWidget);
    p.removeError = null;
    await t.tap(find.byKey(const Key('passkey-remove-k0')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('passkey-remove-confirm')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('passkey-none')), findsOneWidget);
  });

  testWidgets('unsupported device, unavailable server, load error; RU and KK, dark theme', (t) async {
    final p = FakePasskeys()..canHold = false;
    await t.pumpWidget(app(Scaffold(body: PasskeysView(key: UniqueKey(), passkeys: p)), locale: const Locale('ru'), brightness: Brightness.dark));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('passkey-unsupported')), findsOneWidget);
    expect(find.byKey(const Key('passkey-add')), findsNothing);
    expect(find.text('Passkey не настроены'), findsOneWidget);

    p.listError = PasskeyException(PasskeyFailure.unavailable);
    await t.pumpWidget(app(Scaffold(body: PasskeysView(key: UniqueKey(), passkeys: p)), locale: const Locale('kk')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('passkey-unavailable')), findsOneWidget);
    expect(find.textContaining('әзірге қолжетімсіз'), findsOneWidget);

    p.listError = PasskeyException(PasskeyFailure.network);
    await t.pumpWidget(app(Scaffold(body: PasskeysView(key: UniqueKey(), passkeys: p))));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('passkey-retry')), findsOneWidget);
  });
}
