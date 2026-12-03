import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import '../auth/auth_controller.dart';
import 'strings.dart';

/// "Войти" screen. The button opens the existing branded Keycloak page in the system browser; there is no phone/SMS form here.
class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key, required this.controller});

  final AuthController controller;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = controller;
    final theme = Theme.of(context);
    final phase = c.phase;
    final busyPhase = phase == SignInPhase.connecting || phase == SignInPhase.inBrowser || phase == SignInPhase.completing;

    Widget body;
    if (busyPhase) {
      final text = switch (phase) {
        SignInPhase.connecting =>
          c.waking ? ColdStartMessages.of(s.sdkLocale, WarmUpPhase.waking) : s['connecting'],
        SignInPhase.inBrowser => s['inBrowser'],
        _ => s['completing'],
      };
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        const CircularProgressIndicator(key: Key('progress')),
        const SizedBox(height: 24),
        Text(text, key: const Key('status'), textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 24),
        // The wake-up wait can be cancelled. Once the browser is open the user closes it (Back); Cancel then only hides nothing,
        // so it is offered only while connecting.
        if (phase == SignInPhase.connecting)
          OutlinedButton(key: const Key('cancel'), onPressed: c.cancel, child: Text(s['cancel'])),
      ]);
    } else if (phase == SignInPhase.cancelled || phase == SignInPhase.failed || phase == SignInPhase.unavailable || phase == SignInPhase.sessionExpired) {
      final (title, msg) = switch (phase) {
        SignInPhase.cancelled => (s['cancelledTitle'], s['cancelledBody']),
        SignInPhase.unavailable => (s['failedTitle'], ColdStartMessages.of(s.sdkLocale, WarmUpPhase.unavailable)),
        SignInPhase.sessionExpired => (s['expiredTitle'], s['expiredBody']),
        _ => (s['failedTitle'], s['failedBody']),
      };
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(title, key: const Key('result-title'), style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Text(msg, key: const Key('result-body'), textAlign: TextAlign.center),
        const SizedBox(height: 24),
        FilledButton(key: const Key('retry'), onPressed: c.signIn, child: Text(s['retry'])),
        if (phase != SignInPhase.sessionExpired) TextButton(key: const Key('back'), onPressed: c.dismiss, child: Text(s['back'])),
      ]);
    } else {
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        Text('ZANGAR', style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(s['tagline'], textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 40),
        SizedBox(
          width: double.infinity,
          child: FilledButton(key: const Key('sign-in'), onPressed: c.signIn, child: Text(s['signIn'])),
        ),
      ]);
    }

    return Scaffold(
      body: SafeArea(
        child: Center(child: Padding(padding: const EdgeInsets.all(32), child: body)),
      ),
    );
  }
}
