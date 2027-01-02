import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/app.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/ui/sign_in_screen.dart';

class _Browser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

Future<void> _open(
  WidgetTester t, {
  required int codeLength,
  Size size = const Size(400, 800),
}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  final session = IdentitySession(
    config: IdentityConfig.forApp(
      IdentityApp.pro,
      issuer: 'https://idp.test/realms/zangar-dev',
    ),
    store: InMemoryStore(),
    browser: _Browser(),
  );
  await t.pumpWidget(
    MaterialApp(
      theme: proLightTheme(),
      home: SignInScreen(
        auth: ProAuth(session: session),
        requestPhoneCode: (phone) async => NativePhoneChallenge(
          txn: 'txn',
          codeLength: codeLength,
          resendAfter: const Duration(seconds: 60),
          expiresIn: const Duration(minutes: 5),
          cooldown: false,
          pkce: PkceSession(),
          sentAt: DateTime.now(),
        ),
        verifyPhoneCode: (challenge, code) async {},
      ),
    ),
  );
  await t.pumpAndSettle();
  await t.enterText(find.byKey(const Key('phone-field')), '+77019990003');
  await t.pump();
  await t.ensureVisible(find.byKey(const Key('phone-submit')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('phone-submit')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'code page: title, cells follow the server code length, no 4-digit assumption',
    (t) async {
      await _open(t, codeLength: 6);
      expect(find.byKey(const Key('otp-page')), findsOneWidget);
      expect(find.byKey(const Key('otp-title')), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        expect(find.byKey(Key('code-cell-$i')), findsOneWidget);
      }
      expect(find.byKey(const Key('code-cell-6')), findsNothing);
      expect(find.textContaining('6-digit'), findsOneWidget);
      expect(find.byKey(const Key('code-submit')), findsOneWidget);
      // Frame 127:203734: no edit link (the back arrow does it), «Confirm» at the foot, off until the whole code.
      expect(find.byKey(const Key('edit-phone')), findsNothing);
      final submit = find.byKey(const Key('code-submit'));
      expect(t.widget<FilledButton>(submit).onPressed, isNull);
      expect(t.getRect(submit).bottom, 800 - 16);
      await t.enterText(find.byKey(const Key('code-field')), '12345');
      await t.pump();
      expect(t.widget<FilledButton>(submit).onPressed, isNull);
      await t.enterText(find.byKey(const Key('code-field')), '123456');
      await t.pump();
      expect(t.widget<FilledButton>(submit).onPressed, isNotNull);
    },
  );

  testWidgets('the shared OTP field accepts a single keyboard update with a leading zero', (t) async {
    await _open(t, codeLength: 6);
    final field = find.byKey(const Key('code-field'));
    expect(t.widget<TextField>(field).autofillHints, contains(AutofillHints.oneTimeCode));
    await t.showKeyboard(field);
    t.testTextInput.enterText('01 23-456');
    await t.pump();
    expect(t.widget<TextField>(field).controller!.text, '012345');
  });

  testWidgets('code page: back returns to the phone form', (t) async {
    await _open(t, codeLength: 6);
    await t.tap(find.byKey(const Key('otp-back')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('otp-page')), findsNothing);
    expect(find.byKey(const Key('phone-field')), findsOneWidget);
  });

  testWidgets('code page lays out at 320 dp with 200 % text without overflow', (
    t,
  ) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await _open(t, codeLength: 6, size: const Size(320, 568));
    expect(t.takeException(), isNull);
    expect(find.byKey(const Key('otp-page')), findsOneWidget);
  });
}
