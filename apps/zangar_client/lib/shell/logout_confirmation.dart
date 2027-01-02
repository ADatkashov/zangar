import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart' show ZV31, ZV31Text;

import '../account/account_widgets.dart';
import '../auth/auth_controller.dart';
import '../ui/strings.dart';
import 'scope.dart';

/// Ref 45: sign-out asks first. Only an explicit confirmation clears the local account data and
/// signs out; dismissing the dialog keeps the session untouched. Shared by the profile tab and
/// the settings hub (ref 34) so both logout paths behave identically.
Future<void> showLogoutConfirmation(
  BuildContext context,
  AuthController controller,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => const _LogoutDialog(),
  );
  if (ok != true || !context.mounted) return;
  final scope = ShellScope.of(context);
  // Settings (where sign-out lives) is a pushed screen: leave it, otherwise it stays on top of the signed-out root.
  Navigator.of(context).popUntil((route) => route.isFirst);
  scope.profile.clear();
  scope.notifications.clear();
  scope.support.clear();
  await scope.addresses
      .clear(); // the next person on a shared phone must not see these
  await controller.logout();
}

/// V3.1 127:104602: title, what stays, the destructive action and «Отмена».
class _LogoutDialog extends StatelessWidget {
  const _LogoutDialog();
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AccountTheme(builder: (context) {
      final z = ZV31.of(context);
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s['logoutTitle'], style: ZV31Text.title.copyWith(color: z.ink)),
            const SizedBox(height: 10),
            Text(s['logoutBody'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('logout-confirm'),
              style: FilledButton.styleFrom(backgroundColor: z.dangerBg, foregroundColor: z.dangerFg),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(s['logoutConfirm']),
            ),
            const SizedBox(height: 8),
            TextButton(key: const Key('logout-cancel'), onPressed: () => Navigator.of(context).pop(false), child: Text(s['delCancel'])),
          ]),
        ),
      );
    });
  }
}
