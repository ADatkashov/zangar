import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_client/legal/acceptance.dart';
import 'package:zangar_client/account/account_api.dart';
import 'package:zangar_client/booking/repository.dart' show NotConnectedBackend;
import 'package:zangar_client/checkout/scope.dart' show CheckoutScope;
import 'package:zangar_client/home/home_controller.dart' show HomeController;
import 'package:zangar_client/legal/delete_account_screen.dart';
import 'package:zangar_client/legal/legal_screen.dart';
import 'package:zangar_client/legal/registration_screen.dart';
import 'package:zangar_client/shell/address_book.dart' show AddressBook;
import 'package:zangar_client/shell/app_settings.dart' show AppSettings;
import 'package:zangar_client/shell/notification_center.dart' show NotificationCenter;
import 'package:zangar_client/shell/scope.dart' show ShellScope;
import 'package:zangar_client/shell/support_center.dart';
import 'package:zangar_client/shell/user_profile.dart';
import 'package:zangar_client/ui/theme.dart';

import 'checkout_fakes.dart';
import 'profile_test.dart' show FakeProfileServer;
import 'support/fake_account.dart';
import 'support/shot.dart';

Future<void> _pump(WidgetTester t, Widget screen, {SupportApi? support, GlobalKey? shot, ThemeMode mode = ThemeMode.light}) async {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  if (shot != null) phoneChrome(t);
  await t.pumpWidget(RepaintBoundary(
    key: shot,
    child: ShellScope(
      settings: AppSettings(),
      addresses: AddressBook(),
      profile: UserProfile(),
      notifications: NotificationCenter(),
      support: SupportCenter(remote: support),
      home: HomeController(const NotConnectedBackend()),
      child: CheckoutScope(
        picker: FakePicker(),
        uploader: FakeUploader(),
        location: FakeLocation(),
        mapBuilder: FakeMapHandle().builder,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: zangarLightTheme(bundledFonts: shot != null),
          darkTheme: zangarDarkTheme(bundledFonts: shot != null),
          themeMode: mode,
          locale: const Locale('ru'),
          supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: screen,
        ),
      ),
    ),
  ));
  await t.pumpAndSettle();
}

Future<void> _show(WidgetTester t, String key) async {
  await t.scrollUntilVisible(find.byKey(Key(key)), 120, scrollable: find.byType(Scrollable).first);
  await t.pumpAndSettle();
}

bool _enabled(WidgetTester t, String key) {
  final button = find.descendant(of: find.byKey(Key(key), skipOffstage: false), matching: find.bySubtype<FilledButton>(), matchRoot: true, skipOffstage: false);
  return t.widget<ButtonStyleButton>(button).onPressed != null;
}

class _FakeLegal implements LegalApi {
  final accepted = <String>[];

  @override
  Future<void> accept(String document, String version) async => accepted.add('$document:$version');
}

void main() {
  testWidgets('registration needs a name and the agreement, then saves to the profile API', (t) async {
    final server = FakeProfileServer();
    final profile = UserProfile(remote: server);
    final legal = _FakeLegal();
    await _pump(t, RegistrationScreen(profile: profile, legal: legal));
    await _show(t, 'reg-create');
    expect(_enabled(t, 'reg-create'), isFalse);
    await t.enterText(find.byKey(const Key('reg-name')), 'Арслан');
    await t.pump();
    expect(_enabled(t, 'reg-create'), isFalse, reason: 'agreement not accepted yet');
    await _show(t, 'reg-accept');
    await t.tap(find.byKey(const Key('reg-accept')));
    await t.pump();
    expect(_enabled(t, 'reg-create'), isTrue);
    server.offline = true;
    await _show(t, 'reg-create');
    await t.tap(find.byKey(const Key('reg-create')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('reg-failed')), findsOneWidget);
    expect(server.name, isNull);
    expect(legal.accepted, isEmpty, reason: 'nothing is recorded for an account that was not created');
    server.offline = false;
    await t.tap(find.byKey(const Key('reg-create')));
    await t.pumpAndSettle();
    expect(server.name, 'Арслан');
    expect(legal.accepted, ['terms:$shippedLegalVersion', 'privacy:$shippedLegalVersion']);
  });

  testWidgets('the agreement and privacy drafts open and are labelled as drafts', (t) async {
    for (final doc in LegalDoc.values) {
      await _pump(t, LegalScreen(doc: doc));
      expect(find.byKey(Key('legal-${doc.name}')), findsOneWidget);
      expect(find.byKey(const Key('legal-draft')), findsOneWidget);
    }
  });

  testWidgets('delete account asks twice, shows the pending request and lets it be cancelled', (t) async {
    final api = FakeAccount()..failure = StateError('offline');
    await _pump(t, DeleteAccountScreen(api: api));
    await _show(t, 'delete-submit');
    expect(_enabled(t, 'delete-submit'), isFalse);
    await _show(t, 'delete-understand');
    await t.tap(find.byKey(const Key('delete-understand')));
    await t.pump();
    Future<void> submit(String answer) async {
      await _show(t, 'delete-submit');
      await t.tap(find.byKey(const Key('delete-submit')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key(answer)));
      await t.pumpAndSettle();
    }

    await submit('delete-dialog-cancel');
    expect(api.requests, 0);
    await submit('delete-dialog-confirm');
    expect(find.byKey(const Key('delete-failed')), findsOneWidget);
    api.failure = const ActiveOrdersException();
    await submit('delete-dialog-confirm');
    expect(find.textContaining('незавершённые заказы'), findsOneWidget);
    api.failure = null;
    await submit('delete-dialog-confirm');
    expect(find.byKey(const Key('delete-sent')), findsOneWidget);
    expect(find.textContaining('не раньше 23.01.2027'), findsOneWidget);
    await t.tap(find.byKey(const Key('delete-cancel-request')));
    await t.pumpAndSettle();
    expect(api.pending, isFalse);
    expect(find.byKey(const Key('delete-sent')), findsNothing);
  });

  testWidgets('registration and delete account meet tap target and label guidelines', (t) async {
    final handle = t.ensureSemantics();
    for (final screen in <Widget>[RegistrationScreen(profile: UserProfile()), const DeleteAccountScreen()]) {
      await _pump(t, screen);
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    }
    handle.dispose();
  });

  testWidgets('captures: registration and delete account', skip: !shotsEnabled, (t) async {
    await loadShotFonts();
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      final suffix = mode == ThemeMode.light ? '' : '-dark';
      final reg = GlobalKey();
      await _pump(t, RegistrationScreen(profile: UserProfile()), shot: reg, mode: mode);
      await shotOf(t, reg, 'registration$suffix');
      final del = GlobalKey();
      await _pump(t, const DeleteAccountScreen(), shot: del, mode: mode);
      await shotOf(t, del, 'delete-account$suffix');
    }
  });
}
