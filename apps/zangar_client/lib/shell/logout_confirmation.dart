import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart'
    show ZHomeColors, ZHomeScale, zHomeText;

import '../auth/auth_controller.dart';
import '../orders/order_sheets.dart' show LavenderPill;
import '../orders/orders_widgets.dart' show GradientPill;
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

/// Ref 45: white rounded card, red-tinted exit tile, centered copy, gradient «Выйти» and lavender «Отмена».
class _LogoutDialog extends StatelessWidget {
  const _LogoutDialog();
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final u = ZHomeScale.unitFor(
      MediaQuery.sizeOf(context).width.clamp(0, 480).toDouble(),
    );
    double p(double v) => v * u;
    return Dialog(
      backgroundColor: c.card,
      insetPadding: EdgeInsets.symmetric(horizontal: p(40)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(p(32))),
      child: Padding(
        padding: EdgeInsets.fromLTRB(p(40), p(44), p(40), p(40)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: p(150),
              height: p(150),
              decoration: BoxDecoration(
                color: const Color(0x1AE5484D),
                borderRadius: BorderRadius.circular(p(40)),
              ),
              child: Icon(
                Icons.logout_rounded,
                size: p(80),
                color: const Color(0xFFD7263D),
              ),
            ),
            SizedBox(height: p(30)),
            Text(
              s['logoutTitle'],
              textAlign: TextAlign.center,
              style: zHomeText(
                size: p(40),
                weight: FontWeight.w800,
                color: c.ink,
              ),
            ),
            SizedBox(height: p(14)),
            Text(
              s['logoutBody'],
              textAlign: TextAlign.center,
              style: zHomeText(size: p(28), color: c.hint, height: 1.35),
            ),
            SizedBox(height: p(36)),
            SizedBox(
              width: double.infinity,
              child: GradientPill(
                key: const Key('logout-confirm'),
                label: s['logoutConfirm'],
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
            SizedBox(height: p(18)),
            SizedBox(
              width: double.infinity,
              child: LavenderPill(
                key: const Key('logout-cancel'),
                label: s['cancel'],
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
