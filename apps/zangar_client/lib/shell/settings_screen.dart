import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../account/account_widgets.dart';
import '../account/notification_settings_screen.dart';
import '../account/privacy_screen.dart';
import '../auth/auth_controller.dart';
import '../checkout/scope.dart';
import '../config.dart';
import '../legal/delete_account_screen.dart';
import '../security/security_api.dart';
import '../security/security_screen.dart';
import '../ui/strings.dart';
import 'logout_confirmation.dart';
import 'language_settings_screen.dart';
import 'theme_settings_screen.dart';
import 'scope.dart';

export 'language_settings_screen.dart';
export 'theme_settings_screen.dart';

/// Settings (reference settings-2026-12-24): how the app behaves and the account itself. Personal data, addresses,
/// payments and support live on the profile and are not repeated here. Guests see only what works without an account.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});
  final AuthController controller;

  SecurityApi _securityApi(BuildContext context) {
    final api = CheckoutScope.of(context).api;
    return api is SecurityApi ? api as SecurityApi : const NotConnectedSecurityApi();
  }

  void _push(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final settings = ShellScope.of(context).settings;
    return ListenableBuilder(
      listenable: Listenable.merge([settings, controller]),
      builder: (context, _) {
        final signedIn = controller.phase == SignInPhase.signedIn;
        const gap = SizedBox(height: 10);
        return AccountPage(
          listKey: const Key('settings'),
          title: s['settings'],
          backLabel: s['detailsBack'],
          children: [
            AccountCard(children: [
              AccountRow(key: const Key('settings-language-row'), icon: Icons.translate_rounded, label: s['language'], value: s['langName'], onTap: () => _push(context, const LanguageSettingsScreen())),
              AccountRow(
                key: const Key('settings-theme-row'),
                icon: Icons.dark_mode_outlined,
                label: s['profThemeRow'],
                value: switch (settings.themeMode) {
                  ThemeMode.light => s['themeNameLight'],
                  ThemeMode.dark => s['themeNameDark'],
                  ThemeMode.system => s['themeNameSystem'],
                },
                onTap: () => _push(context, const ThemeSettingsScreen()),
              ),
              // 127:104349 draws no navigator row; it appears only after a navigator was remembered, so the choice can be undone.
              const _NavigatorRow(),
              if (signedIn) AccountRow(key: const Key('settings-notifications'), icon: Icons.notifications_none_rounded, label: s['notifications'], onTap: () => _push(context, const NotificationSettingsScreen())),
              AccountRow(key: const Key('settings-confidentiality'), icon: Icons.verified_user_outlined, label: s['accPrivacy'], onTap: () => _push(context, const PrivacyScreen())),
              if (signedIn) AccountRow(key: const Key('settings-security'), icon: Icons.lock_outline_rounded, label: s['secTitle'], value: s['secRowSub'], onTap: () => _push(context, SecurityScreen(api: _securityApi(context)))),
            ]),
            gap,
            AccountCard(children: [
              AccountRow(key: const Key('settings-about'), icon: Icons.info_outline_rounded, label: s['aboutApp'], onTap: () => _showAbout(context)),
              if (signedIn) ...[
                AccountRow(key: const Key('settings-logout'), icon: Icons.logout_rounded, label: s['profLogoutRow'], chevron: false, onTap: () => showLogoutConfirmation(context, controller)),
                AccountRow(key: const Key('settings-delete-account'), icon: Icons.delete_outline_rounded, label: s['delRow'], onTap: () => _push(context, const DeleteAccountScreen())),
              ],
            ]),
          ],
        );
      },
    );
  }

  void _showAbout(BuildContext context) {
    final s = Strings.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s['aboutApp']),
        content: Text('ZANGAR v${AppConfig.version}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['cancel'])),
        ],
      ),
    );
  }
}

/// The remembered external navigator, drawn like the neighbouring [AccountRow]s; nothing while none is remembered.
class _NavigatorRow extends StatelessWidget {
  const _NavigatorRow();

  @override
  Widget build(BuildContext context) {
    final launcher = MapsScope.of(context);
    return ListenableBuilder(
      listenable: launcher,
      builder: (context, _) => FutureBuilder<NavApp?>(
        future: launcher.preferred(),
        builder: (context, remembered) => remembered.data == null ? const SizedBox.shrink() : _tile(),
      ),
    );
  }

  Widget _tile() => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        return ListTileTheme.merge(
          iconColor: z.ink,
          // A two-line ListTile with small text shrinks to its content: the padding keeps the row's height.
          minVerticalPadding: 12,
          horizontalTitleGap: 12,
          titleTextStyle: ZV31Text.subtitle.copyWith(color: z.ink),
          subtitleTextStyle: ZV31Text.caption.copyWith(color: z.inkMuted),
          child: NavigatorPreferenceTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: AccountGlyph(icon: Icons.navigation_outlined, color: z.ink),
          ),
        );
      });
}
