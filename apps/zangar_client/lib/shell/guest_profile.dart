import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_controller.dart';
import '../auth/auth_guard.dart';
import '../config.dart';
import '../ui/ref_widgets.dart';
import '../ui/strings.dart';
import 'settings_screen.dart';
import 'support_screen.dart';

/// The signed-out Profile tab (Guest Mode): an invitation + the settings/support entries that make sense
/// without an account. Opening it never forces the sign-in form; the user chooses when to enter.
/// Restyled onto the same Ref components as the signed-in profile (2026-12-16, device guest capture
/// showed the old Material-default look next to the signed-in design).
class GuestProfileScreen extends StatelessWidget {
  const GuestProfileScreen({super.key, required this.controller});
  final AuthController controller;

  Future<void> _login(BuildContext context) => AuthGuard.pushSignIn(context);

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return RefBackdrop(
      child: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('guest-profile'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(s['profile'], style: refText(context, size: 25, weight: FontWeight.w800)),
            const SizedBox(height: 14),
            RefCard(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(
                  child: Container(
                    width: 72,
                    height: 72,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.tile, shape: BoxShape.circle),
                    child: Icon(Icons.person_outline_rounded, size: 36, color: c.accent),
                  ),
                ),
                const SizedBox(height: 14),
                Text(s['guestTitle'], key: const Key('guest-title'), textAlign: TextAlign.center, style: refText(context, size: 19, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(s['guestBody'], textAlign: TextAlign.center, style: refText(context, size: 13.5, weight: FontWeight.w500, color: c.hint, height: 1.35)),
                const SizedBox(height: 18),
                RefGradientButton(buttonKey: const Key('guest-login'), label: s['guestLogin'], onPressed: () => _login(context)),
              ]),
            ),
            const SizedBox(height: 14),
            RefGroup(rows: [
              RefRow(key: const Key('guest-settings'), icon: Icons.settings_outlined, label: s['settings'], onTap: () => _push(context, SettingsScreen(controller: controller))),
              RefRow(key: const Key('guest-support'), icon: Icons.headset_mic_outlined, label: s['support'], onTap: () => AuthGuard.require(context, reasonKey: 'authGuardSupport', action: () => _push(context, const SupportScreen()))),
            ]),
            const SizedBox(height: 18),
            Text(s['guestLegalPending'], key: const Key('guest-legal-pending'), style: refText(context, size: 12.5, weight: FontWeight.w500, color: c.hint, height: 1.35)),
            const SizedBox(height: 10),
            if (AppConfig.environmentLabel.isNotEmpty) Text('${s['env']}: ${AppConfig.environmentLabel}', style: refText(context, size: 12.5, weight: FontWeight.w500, color: c.hint)),
          ],
        ),
      ),
    );
  }
}
