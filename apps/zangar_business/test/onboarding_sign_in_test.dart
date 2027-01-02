import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_business/auth/biz_auth.dart';
import 'package:zangar_business/shell/app_settings.dart';
import 'package:zangar_business/ui/sign_in_screen.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'onboarding_flow_test.dart' show app;

class _Session implements IdentitySession {
  String? phone;
  String? code;

  @override
  Stream<IdentityEvent> get events => const Stream.empty();

  @override
  Future<NativePhoneChallenge> requestPhoneCode(String value) async {
    phone = value;
    return NativePhoneChallenge(
      txn: 'test transaction',
      codeLength: 6,
      resendAfter: const Duration(seconds: 60),
      expiresIn: const Duration(seconds: 120),
      cooldown: false,
      pkce: PkceSession(),
      sentAt: DateTime.now(),
    );
  }

  @override
  Future<void> verifyPhoneCode(
    NativePhoneChallenge challenge,
    String value,
  ) async {
    code = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'auth uses default country and the OTP length given by Identity',
    (tester) async {
      final session = _Session();
      final auth = BizAuth(session: session);
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        app(SignInScreen(auth: auth, settings: AppSettings())),
      );
      final phone = find.byKey(const Key('phone-field'));
      expect(find.text('Вход в бизнес-аккаунт'), findsOneWidget);
      expect(find.byKey(const Key('phone-dial')), findsOneWidget);
      expect(find.text('+7'), findsOneWidget);
      final next = find.byKey(const Key('phone-submit'));
      // the button stays off until the number is complete
      await tester.enterText(phone, '700123');
      await tester.pump();
      expect(tester.widget<ButtonStyleButton>(next).enabled, isFalse);
      // a pasted full number is cleaned up and grouped
      await tester.enterText(phone, '+7 (700) 123-45-67');
      await tester.pump();
      expect(tester.widget<TextField>(phone).controller!.text, '700 123 45 67');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();

      expect(session.phone, '+77001234567');
      expect(find.text('Введите код'), findsOneWidget);
      final field = find.byKey(const Key('code-field'));
      expect(
        tester.widget<TextField>(field).autofillHints,
        contains(AutofillHints.oneTimeCode),
      );
      await tester.showKeyboard(field);
      tester.testTextInput.enterText('0123456');
      await tester.pump();
      final confirm = find.byKey(const Key('code-submit'));
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(session.code, '012345');
      expect(auth.phase, BizAuthPhase.signedIn);
    },
  );
  testWidgets('sign in fits 320dp at 200% text', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final auth = BizAuth(session: _Session());
    addTearDown(auth.dispose);
    await t.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(320, 568), textScaler: TextScaler.linear(2)),
      child: app(SignInScreen(auth: auth, settings: AppSettings())),
    ));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
