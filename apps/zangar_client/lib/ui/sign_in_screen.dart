import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';

import '../auth/auth_controller.dart';
import 'strings.dart';
import 'theme.dart';

/// "Войти" screen. The button opens the existing branded Keycloak page in the system browser; there is no phone/SMS form here.
class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key, required this.controller, this.onLanguage});

  final AuthController controller;

  /// Manual RU/KK/EN override (null hides the switcher).
  final ValueChanged<String>? onLanguage;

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
      body = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s['welcomeTitle'], key: const Key('welcome-title'), style: theme.textTheme.headlineMedium),
        const SizedBox(height: ZSpace.sm),
        Text(s['welcomeBody'], style: theme.textTheme.bodyLarge?.copyWith(color: ZColors.muted)),
        const SizedBox(height: ZSpace.xl),
        FilledButton(key: const Key('sign-in'), onPressed: c.signIn, child: Text(s['signIn'])),
        const SizedBox(height: ZSpace.md),
        Text(s['smsHint'], textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: ZColors.muted)),
      ]);
    }

    final showHeader = !busyPhase;
    return Scaffold(
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: ZSpace.xs,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.home_repair_service, color: ZColors.indigo),
                  const SizedBox(width: ZSpace.sm),
                  Text('ZANGAR', style: theme.textTheme.titleLarge, textScaler: TextScaler.noScaling),
                ]),
                if (showHeader && onLanguage != null) _LanguageSwitch(current: s.sdkLocale, onChanged: onLanguage!),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(ZSpace.lg),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height * 0.6),
                child: Center(child: body),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _LanguageSwitch extends StatelessWidget {
  const _LanguageSwitch({required this.current, required this.onChanged});
  final String current;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final code in const ['ru', 'kk', 'en'])
        Semantics(
          button: true,
          selected: code == current,
          label: code.toUpperCase(),
          excludeSemantics: true,
          child: InkWell(
            key: Key('lang-$code'),
            borderRadius: BorderRadius.circular(999),
            onTap: () => onChanged(code),
            child: Container(
              constraints: const BoxConstraints(minWidth: ZSpace.minTarget, minHeight: ZSpace.minTarget),
              alignment: Alignment.center,
              child: Text(
                code.toUpperCase(),
                style: TextStyle(fontWeight: code == current ? FontWeight.w800 : FontWeight.w500, color: code == current ? ZColors.indigo : ZColors.muted),
              ),
            ),
          ),
        ),
    ]);
  }
}
