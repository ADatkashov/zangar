import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';

import '../auth/control_auth.dart';
import '../config.dart';
import 'strings.dart';

/// Sign-in page. The phone and SMS-code screens live in the app (ADR-009); the system browser is only the fallback, and for a
/// production Control (password + TOTP, no SMS) the only path.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.auth});
  final ControlAuth auth;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final PhoneSignInController _phone = PhoneSignInController(
    requestCode: widget.auth.session.requestPhoneCode,
    verifyCode: widget.auth.session.verifyPhoneCode,
    onSignedIn: widget.auth.completeNative,
    onBrowserFallback: widget.auth.signIn,
  );

  /// In-app phone sign-in is on for this build.
  bool get _nativePhone => AppConfig.environmentLabel.toUpperCase() == 'DEV';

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
    final busy = auth.phase == ControlAuthPhase.signingIn;
    final note = switch (auth.phase) {
      ControlAuthPhase.cancelled => s['signInCancelled'],
      ControlAuthPhase.failed => s['signInFailed'],
      ControlAuthPhase.sessionExpired => s['sessionExpired'],
      ControlAuthPhase.signingIn => s['signingIn'],
      _ => null,
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(ZSpace.lg),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.admin_panel_settings_outlined, size: 40, color: z.primary),
              const SizedBox(height: ZSpace.md),
              Text(s['signInTitle'], key: const Key('sign-in-title'), style: t.headlineMedium),
              const SizedBox(height: ZSpace.sm),
              Text(s['signInBody'], style: t.bodyLarge?.copyWith(color: z.muted)),
              const SizedBox(height: ZSpace.lg),
              if (_nativePhone && !busy)
                PhoneSignInView(controller: _phone)
              else
                FilledButton(key: const Key('sign-in'), onPressed: busy ? null : auth.signIn, child: Text(s['signIn'])),
              if (note != null) ...[
                const SizedBox(height: ZSpace.md),
                Text(note, key: const Key('sign-in-note'), style: t.bodyMedium?.copyWith(color: auth.phase == ControlAuthPhase.failed ? z.danger : z.muted)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
