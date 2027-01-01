import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_pro/auth/pro_auth.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/shell/app_settings.dart';
import 'package:zangar_pro/shell/profile_passkey_screen.dart';
import 'package:zangar_pro/ui/dashboard_screen.dart';
import 'package:zangar_pro/ui/dashboard_states.dart';
import 'package:zangar_pro/ui/sign_in_screen.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import 'capture_fixtures.dart';
import 'fake_jobs.dart' as ui show FakeApi;
import 'shot.dart';

/// V3.1 captures of sign-in, the profile screens and the account states at the Figma frame size (390x844).
const _frame = Size(390, 844);

class _Browser implements AuthBrowser {
  @override
  Future<Uri?> authorize(Uri url, String scheme) async => null;
}

Widget _signIn() => SignInScreen(
  auth: ProAuth(
    session: IdentitySession(
      config: IdentityConfig.forApp(IdentityApp.pro, issuer: 'https://idp.test/realms/zangar-dev'),
      store: InMemoryStore(),
      browser: _Browser(),
    ),
  ),
  settings: AppSettings(),
  requestPhoneCode: (phone) async => NativePhoneChallenge(
    txn: 'txn',
    codeLength: 6,
    resendAfter: const Duration(seconds: 42),
    expiresIn: const Duration(minutes: 5),
    cooldown: false,
    pkce: PkceSession(),
    sentAt: DateTime.now(),
  ),
  verifyPhoneCode: (challenge, code) async {},
);

ui.FakeApi _profileApi() => tripApi()
  ..meData = const ProMe(
    name: 'Тестовый мастер',
    partnerName: 'Тестовая компания',
    available: true,
    ratingAvg: 4.9,
    publishedReviews: 38,
    totalReviews: 40,
    completedJobs: 128,
    specialtyRu: 'Сантехник',
    specialtyKk: 'Сантехник',
    specialtyEn: 'Plumber',
    verified: true,
    experienceYears: 7,
  );

/// The three looks of one screen: light as the frame, dark, and Kazakh at 320 dp with 200 % text.
Future<void> _looks(WidgetTester t, String name, Widget Function() screen, {Future<void> Function(WidgetTester)? settle}) async {
  await captureScreen(t, name, screen(), logical: _frame, statusInset: 34, settle: settle);
  await t.pumpWidget(const SizedBox());
  await captureScreen(t, '${name}_dark', screen(), logical: _frame, statusInset: 34, mode: ThemeMode.dark, settle: settle);
  await t.pumpWidget(const SizedBox());
  await captureScreen(t, '${name}_320', screen(), logical: const Size(320, 640), textScale: 2, locale: const Locale('kk'), settle: settle);
  await t.pumpWidget(const SizedBox());
}

void registerV31ProfileCaptures() {
  testWidgets('capture v31 sign-in', skip: !shotsEnabled, (t) async {
    await _looks(t, 'v31_signin', _signIn);
    await _looks(
      t,
      'v31_otp',
      _signIn,
      settle: (t) async {
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('phone-field')), '+77019990003');
        await t.pump();
        await t.ensureVisible(find.byKey(const Key('phone-submit')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('phone-submit')));
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('capture v31 account states', skip: !shotsEnabled, (t) async {
    for (final (name, code, status) in [
      ('v31_waiting', 'not_a_specialist', 403),
      ('v31_restricted', 'account_restricted', 403),
      ('v31_deactivated', 'specialist_deactivated', 403),
      ('v31_server_error', 'error', 500),
      ('v31_load_error', 'error', 401),
    ]) {
      await _looks(t, name, () {
        final api = ui.FakeApi([])..meError = JobsApiException(status, code);
        return Scaffold(body: DashboardScreen(api: api, onSignOut: () {}));
      });
    }
    await _looks(t, 'v31_offline', () => Scaffold(body: DashboardOfflineState(onRetry: () {})));
    await _looks(t, 'v31_linked', () => Scaffold(body: DashboardLinkedSuccess(me: _profileApi().meData, onContinue: () {})));
    await captureScreen(t, 'v31_loading', const Scaffold(body: DashboardLoadingSkeleton()), logical: _frame, statusInset: 34);
  });

  testWidgets('capture v31 profile', skip: !shotsEnabled, (t) async {
    Future<void> Function(WidgetTester) open(List<String> keys) => (t) async {
      await t.pumpAndSettle();
      await tab(t, 'tab-profile');
      for (final key in keys) {
        final target = find.byKey(Key(key));
        for (var i = 0; i < 8 && target.evaluate().isEmpty; i++) {
          await t.drag(find.byType(ListView).last, const Offset(0, -250));
          await t.pumpAndSettle();
        }
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await t.tap(target);
        await t.pumpAndSettle();
      }
    };
    for (final (name, keys) in const [
      ('v31_profile', <String>[]),
      ('v31_mydata', ['profile-data']),
      ('v31_company', ['profile-company']),
      ('v31_spec', ['profile-spec']),
      ('v31_settings', ['profile-app-settings']),
      ('v31_signout', ['profile-app-settings', 'settings-sign-out']),
      ('v31_language', ['profile-app-settings', 'settings-language']),
      ('v31_theme', ['profile-app-settings', 'settings-theme']),
      ('v31_security', ['profile-security']),
      ('v31_devices', ['profile-security', 'security-devices']),
      ('v31_help', ['profile-help']),
    ]) {
      await _looks(t, name, () => shell(_profileApi()), settle: open(keys));
    }
    await _looks(t, 'v31_passkey', () => PasskeyScope(passkeys: CapturePasskeys(), child: const ProfilePasskeyScreen()));
  });
}
