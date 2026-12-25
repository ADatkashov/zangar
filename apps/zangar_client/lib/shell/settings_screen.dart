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
        final gap = SizedBox(height: accountPx(context, 34));
        return AccountPage(
          listKey: const Key('settings'),
          title: s['settings'],
          backLabel: s['detailsBack'],
          children: [
            AccountCard(children: [
              if (signedIn) ...[
                AccountRow(key: const Key('settings-notifications'), icon: Icons.notifications_none_rounded, label: s['notifications'], onTap: () => _push(context, const NotificationSettingsScreen())),
                AccountRow(key: const Key('settings-security'), icon: Icons.verified_user_outlined, label: s['secTitle'], onTap: () => _push(context, SecurityScreen(api: _securityApi(context)))),
                AccountRow(key: const Key('settings-devices'), icon: Icons.devices_outlined, label: s['accDevices'], onTap: () => _push(context, SecurityScreen(api: _securityApi(context), section: SecuritySection.devices))),
              ],
              AccountRow(key: const Key('settings-confidentiality'), icon: Icons.lock_outline_rounded, label: s['accPrivacy'], onTap: () => _push(context, const PrivacyScreen())),
            ]),
            gap,
            AccountCard(children: [
              AccountRow(key: const Key('settings-language-row'), icon: Icons.language_rounded, label: s['language'], value: s['langName'], onTap: () => _push(context, const LanguageSettingsScreen())),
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
              const _NavigatorRow(),
              AccountRow(key: const Key('settings-about'), icon: Icons.info_outline_rounded, label: s['aboutApp'], value: 'v${AppConfig.version}', onTap: () => _showAbout(context)),
            ]),
            if (signedIn) ...[
              gap,
              AccountCard(children: [
                AccountRow(key: const Key('settings-logout'), icon: Icons.logout_rounded, label: s['profLogoutRow'], danger: true, onTap: () => showLogoutConfirmation(context, controller)),
                AccountRow(key: const Key('settings-delete-account'), icon: Icons.delete_outline_rounded, label: s['delRow'], danger: true, onTap: () => _push(context, const DeleteAccountScreen())),
              ]),
            ],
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

/// The remembered external navigator, drawn like the neighbouring [AccountRow]s.
class _NavigatorRow extends StatelessWidget {
  const _NavigatorRow();

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    double p(double v) => accountPx(context, v);
    return ListTileTheme.merge(
      iconColor: c.accent,
      // A two-line ListTile with small text shrinks to its content, ignoring any minimum height: the padding
      // keeps the row above the 48dp tap target.
      minVerticalPadding: 10,
      horizontalTitleGap: p(36),
      titleTextStyle: zHomeText(size: p(34), weight: FontWeight.w700, color: c.ink, height: 1.2),
      subtitleTextStyle: zHomeText(size: p(28), weight: FontWeight.w500, color: c.hint),
      child: NavigatorPreferenceTile(contentPadding: EdgeInsets.symmetric(horizontal: p(38))),
    );
  }
}
