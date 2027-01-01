import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../auth/auth_controller.dart';
import '../auth/auth_guard.dart';
import '../config.dart';
import '../ui/strings.dart';
import 'city_picker_screen.dart';
import 'scope.dart';
import 'settings_screen.dart';
import 'support_screen.dart';

/// The signed-out Profile tab (Guest Mode, V3.1 127:104284): an invitation and what works without an account. Opening it
/// never forces the sign-in form; the user chooses when to enter.
class GuestProfileScreen extends StatelessWidget {
  const GuestProfileScreen({super.key, required this.controller});
  final AuthController controller;

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AccountTheme(builder: (context) {
      final z = ZV31.of(context);
      final home = ShellScope.of(context).home;
      return ColoredBox(
        color: z.bg,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ZV31AppBar.root(title: s['profile']),
          Expanded(
            child: ListView(
              key: const Key('guest-profile'),
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              children: [
                Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle),
                    child: Icon(Icons.person_outline_rounded, size: 40, color: z.primary),
                  ),
                ),
                const SizedBox(height: 16),
                Text(s['guestTitle'], key: const Key('guest-title'), textAlign: TextAlign.center, style: ZV31Text.section.copyWith(color: z.ink)),
                const SizedBox(height: 12),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(s['guestBody'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted))),
                const SizedBox(height: 12),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: FilledButton(key: const Key('guest-login'), onPressed: () => AuthGuard.pushSignIn(context), child: Text(s['guestLogin'], textAlign: TextAlign.center))),
                const SizedBox(height: 40),
                ListenableBuilder(
                  listenable: home,
                  builder: (context, _) => AccountCard(children: [
                    AccountRow(key: const Key('guest-city'), icon: Icons.location_on_outlined, label: s['guestCityRow'], value: home.cityName, onTap: () => openCityPicker(context)),
                    AccountRow(key: const Key('guest-settings'), icon: Icons.light_mode_outlined, label: s['settings'], value: s['guestSettingsSub'], onTap: () => _push(context, SettingsScreen(controller: controller))),
                    AccountRow(key: const Key('guest-faq'), icon: Icons.help_outline_rounded, label: s['supportFaqTitle'], onTap: () => _push(context, const SupportFaqScreen())),
                    // Not on the V3.1 frame: the way to support, which continues after sign-in.
                    AccountRow(key: const Key('guest-support'), icon: Icons.headset_mic_outlined, label: s['support'], onTap: () => AuthGuard.require(context, reasonKey: 'authGuardSupport', action: () => _push(context, const SupportScreen()))),
                  ]),
                ),
                const SizedBox(height: 10),
                if (AppConfig.environmentLabel.isNotEmpty) Text('${s['env']}: ${AppConfig.environmentLabel}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ],
            ),
          ),
        ]),
      );
    });
  }
}
