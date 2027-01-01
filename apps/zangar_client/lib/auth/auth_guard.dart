import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;
import '../shell/scope.dart';
import '../ui/sign_in_screen.dart';
import '../ui/strings.dart';
import 'auth_controller.dart';

/// Lazy authentication (Guest Mode): public browsing never asks for sign-in; only a protected action does,
/// with an explanation sheet and a way back that preserves the user's context.
///
/// [require] runs [action] at once when signed in. As a guest it shows the reason sheet; choosing sign-in
/// pushes the existing phone-OTP screen, and on success [action] runs — the interrupted intent (open this
/// service's checkout, favourite this service, open my orders) resumes where it left off. Cancelling the
/// sheet or the sign-in leaves the user exactly where they were, nothing is lost and nothing is submitted.
abstract final class AuthGuard {
  static bool isSignedIn(BuildContext context) {
    final auth = ShellScope.of(context).auth;
    return auth == null || auth.phase == SignInPhase.signedIn; // no auth in scope (legacy harnesses): allow
  }

  static Future<void> require(BuildContext context, {required String reasonKey, required VoidCallback action}) async {
    final scope = ShellScope.of(context);
    final auth = scope.auth;
    if (auth == null || auth.phase == SignInPhase.signedIn) {
      action();
      return;
    }
    final s = Strings.of(context);
    // V3.1 127:102754: the reason as the sheet title, why a number is needed, sign in or not now.
    final login = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      builder: (_) => AccountTheme(
        builder: (context) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
              ZV31SheetHeader(key: const Key('auth-guard-reason'), title: s[reasonKey], closeLabel: s['back']),
              Text(s['authGuardBody'], style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted)),
              FilledButton(key: const Key('auth-guard-login'), onPressed: () => Navigator.of(context).pop(true), child: Text(s['authGuardLogin'])),
              TextButton(key: const Key('auth-guard-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(s['authGuardLater'])),
            ]),
          ),
        ),
      ),
    );
    if (login != true || !context.mounted) return;
    await pushSignIn(context);
    if (context.mounted && auth.phase == SignInPhase.signedIn) action();
  }

  /// Pushes the phone sign-in screen and closes it the moment the session lands (as the home route it was
  /// replaced by the app-level switch; as a pushed route it must pop itself).
  static Future<void> pushSignIn(BuildContext context) async {
    final scope = ShellScope.of(context);
    final auth = scope.auth;
    if (auth == null) return;
    final nav = Navigator.of(context);
    void onAuth() {
      if (auth.phase == SignInPhase.signedIn && nav.canPop()) nav.pop();
    }

    auth.addListener(onAuth);
    try {
      await nav.push(MaterialPageRoute<void>(builder: (_) => SignInScreen(controller: auth, onLanguage: scope.settings.setLanguage)));
    } finally {
      auth.removeListener(onAuth);
    }
  }
}
