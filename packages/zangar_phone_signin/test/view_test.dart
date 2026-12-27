import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

Widget host(PhoneSignInController c, {Locale locale = const Locale('ru'), double scale = 1}) => MaterialApp(
      theme: zangarLightTheme(),
      locale: locale,
      supportedLocales: const [Locale('ru'), Locale('kk'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      home: Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: PhoneSignInView(controller: c)))),
    );

void main() {
  late DateTime now;
  late List<String> events;
  Object? verifyFailure;

  PhoneSignInController make() => PhoneSignInController(
        requestCode: (phone) async {
          events.add('request $phone');
          return NativePhoneChallenge(
              txn: 'T' * 43,
              codeLength: 6,
              resendAfter: const Duration(seconds: 60),
              expiresIn: const Duration(seconds: 120),
              cooldown: false,
              pkce: PkceSession(),
              sentAt: now);
        },
        verifyCode: (c, code) async {
          events.add('verify $code');
          if (verifyFailure != null) throw verifyFailure!;
        },
        onSignedIn: () async => events.add('signedIn'),
        onBrowserFallback: () async => events.add('browser'),
        now: () => now,
      );

  setUp(() {
    now = DateTime.utc(2026, 12, 6, 12);
    events = [];
    verifyFailure = null;
  });

  testWidgets('invalid number shows the error and sends nothing', (tester) async {
    final c = make();
    await tester.pumpWidget(host(c));
    await tester.enterText(find.byKey(const Key('phone-field')), '123');
    await tester.pump();
    // incomplete number: the button stays off, the keyboard action shows the error and sends nothing
    expect(tester.widget<FilledButton>(find.byKey(const Key('phone-submit'))).onPressed, isNull);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.byKey(const Key('phone-error')), findsOneWidget);
    expect(events, isEmpty);
  });

  testWidgets('phone, code, signed in; the number is masked on the code screen', (tester) async {
    final c = make();
    await tester.pumpWidget(host(c));
    await tester.enterText(find.byKey(const Key('phone-field')), '+7 701 123 45 67');
    await tester.pump();
    await tester.tap(find.byKey(const Key('phone-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('code-field')), findsOneWidget);
    expect(find.textContaining('+77011234567'), findsNothing);
    await tester.enterText(find.byKey(const Key('code-field')), '123456');
    await tester.tap(find.byKey(const Key('code-submit')));
    await tester.pumpAndSettle();
    expect(events, ['request +77011234567', 'verify 123456', 'signedIn']);
  });

  testWidgets('code cells follow the server challenge length and fill as typed', (tester) async {
    final c = make();
    await tester.pumpWidget(host(c));
    await tester.enterText(find.byKey(const Key('phone-field')), '+77011234567');
    await tester.pump();
    await tester.tap(find.byKey(const Key('phone-submit')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      expect(find.byKey(Key('code-cell-$i')), findsOneWidget);
    }
    await tester.enterText(find.byKey(const Key('code-field')), '42');
    await tester.pump();
    expect(find.text('4'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a wrong code shows the server error and keeps the screen', (tester) async {
    final c = make();
    await tester.pumpWidget(host(c));
    await tester.enterText(find.byKey(const Key('phone-field')), '+77011234567');
    await tester.pump();
    await tester.tap(find.byKey(const Key('phone-submit')));
    await tester.pumpAndSettle();
    verifyFailure = NativeSignInException(NativeSignInError.invalidCode);
    await tester.enterText(find.byKey(const Key('code-field')), '000000');
    await tester.tap(find.byKey(const Key('code-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('code-error')), findsOneWidget);
    expect(find.byKey(const Key('code-field')), findsOneWidget);
  });

  testWidgets('resend is disabled during the server cooldown', (tester) async {
    final c = make();
    await tester.pumpWidget(host(c));
    await tester.enterText(find.byKey(const Key('phone-field')), '+77011234567');
    await tester.pump();
    await tester.tap(find.byKey(const Key('phone-submit')));
    await tester.pumpAndSettle();
    final button = tester.widget<TextButton>(find.byKey(const Key('resend')));
    expect(button.onPressed, isNull);
  });

  for (final lang in ['ru', 'kk', 'en']) {
    testWidgets('both screens fit a 320 dp wide phone at 200% text in $lang', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = make();
      await tester.pumpWidget(host(c, locale: Locale(lang), scale: 2));
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byKey(const Key('phone-field')), '+77011234567');
      await tester.pump();
      await tester.tap(find.byKey(const Key('phone-submit')), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('code-field')), findsOneWidget);
    });
  }
}
