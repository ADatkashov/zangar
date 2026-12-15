import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../auth/pro_auth.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// Sign-in page. The phone and SMS-code screens live in the app (ADR-009); the system browser is only the fallback, and for a
/// production Control (password + TOTP, no SMS) the only path.
class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    required this.auth,
    this.requestPhoneCode,
    this.verifyPhoneCode,
  });
  final ProAuth auth;

  /// Test seams for the design captures (the real session methods by default):
  /// the OTP screen needs a server challenge, which a headless test cannot ask
  /// the real Identity session for. Production passes null.
  final RequestPhoneCode? requestPhoneCode;
  final VerifyPhoneCode? verifyPhoneCode;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final PhoneSignInController _phone = PhoneSignInController(
    requestCode: widget.requestPhoneCode ?? widget.auth.session.requestPhoneCode,
    verifyCode: widget.verifyPhoneCode ?? widget.auth.session.verifyPhoneCode,
    onSignedIn: widget.auth.completeNative,
    onBrowserFallback: widget.auth.signIn,
  );

  /// In-app phone sign-in is on for this build.
  bool get _nativePhone => true;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = widget.auth;
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final busy = auth.phase == ProAuthPhase.signingIn;
    final note = switch (auth.phase) {
      ProAuthPhase.cancelled => s['signInCancelled'],
      ProAuthPhase.failed => s['signInFailed'],
      ProAuthPhase.sessionExpired => s['sessionExpired'],
      ProAuthPhase.signingIn => s['signingIn'],
      _ => null,
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(ZSpace.lg),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Ref 2: centered brand block, then the left-aligned title and hint.
              Align(
                alignment: Alignment.center,
                child: Column(
                  children: [
                    const ProHouseMark(size: 76),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: 'ZANGAR ', style: TextStyle(color: z.ink)),
                          TextSpan(text: 'Pro', style: TextStyle(color: ProPalette.emeraldBright, fontWeight: FontWeight.w500)),
                        ],
                      ),
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(fontFamily: 'Manrope', fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 1.5),
                    ),
                    Text(
                      'HOME SERVICES',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(fontSize: 11, letterSpacing: 5, color: z.ink, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
              Text(
                s['signInTitle'],
                key: const Key('sign-in-title'),
                style: TextStyle(fontFamily: 'Manrope', fontSize: 30, fontWeight: FontWeight.w800, color: z.ink, height: 1.25),
              ),
              const SizedBox(height: ZSpace.sm),
              Text(s['signInBody'], style: t.bodyLarge?.copyWith(color: z.muted, fontSize: 15.5)),
              const SizedBox(height: ZSpace.lg),
              if (_nativePhone && !busy)
                PhoneSignInView(controller: _phone)
              else
                FilledButton(key: const Key('sign-in'), onPressed: busy ? null : auth.signIn, child: Text(s['signIn'])),
              if (note != null) ...[
                const SizedBox(height: ZSpace.md),
                Text(note, key: const Key('sign-in-note'), style: t.bodyMedium?.copyWith(color: auth.phase == ProAuthPhase.failed ? z.danger : z.muted)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
