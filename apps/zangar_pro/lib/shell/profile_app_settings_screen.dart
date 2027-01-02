import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../config.dart';
import '../ui/notifications_screen.dart';
import '../ui/strings.dart';
import '../jobs/jobs_api.dart';
import 'app_settings.dart';
import 'profile_sheets.dart';
import 'profile_widgets.dart';
import 'profile_green_scaffold.dart';
import 'profile_notifications_row.dart';

/// Ref 70 «Настройки приложения»: notifications, language, theme, about (version) and sign-out.
/// Geolocation / photo-camera / offline switches from the reference are intentionally absent:
/// the first two are OS permissions (no permission plugin in this app) and offline mode does not
/// exist, so no fake switches are shown.
class ProfileAppSettingsScreen extends StatelessWidget {
  const ProfileAppSettingsScreen({
    super.key,
    required this.settings,
    required this.api,
    required this.onSignOut,
  });

  final AppSettings settings;
  final JobsApi api;
  final VoidCallback onSignOut;

  Future<void> _openNotifications(BuildContext context, Strings s) {
    final Widget screen = PushSettingsScreen.available()
        // 127:203942 draws no offers row: the marketing consent, which must stay withdrawable, is kept here.
        ? PushSettingsScreen(
            service: PushService.active!,
            languageCode: s.lang,
            footer: [
              if (AccountMarketingScreen.available())
                Builder(
                  builder: (context) => ListTile(
                    key: const Key('settings-marketing'),
                    title: Text(marketingConsentTitle(s.lang)),
                    subtitle: Text(marketingConsentSubtitle(s.lang)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => AccountMarketingScreen.of(PushService.active!, languageCode: s.lang),
                      ),
                    ),
                  ),
                ),
            ],
          )
        : ProNotificationsScreen(load: api.notifications, markRead: api.markNotificationsRead, api: api);
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  /// Ref 70 names the environment next to the version («1.1.0 (DEV)»).
  String _versionValue(Strings s) {
    final version = s['versionLabel'].replaceAll('{v}', AppConfig.version);
    const env = AppConfig.environmentLabel;
    return env.isEmpty ? version : '$version (${env.toUpperCase()})';
  }

  Future<void> _signOut(BuildContext context) async {
    if (await confirmProfileSignOut(context)) {
      if (context.mounted) Navigator.of(context).pop();
      onSignOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProfileGreenScaffold(
      title: s['appSettingsTitle'],
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          key: const Key('app-settings'),
          padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
          children: [
            ProfileMenuRow(
              key: const Key('settings-language'),
              icon: Icons.translate_rounded,
              label: s['language'],
              value: profileLanguageName(s.lang),
              onTap: () => showProfileLanguageSheet(context, settings),
            ),
            ProfileMenuRow(
              key: const Key('settings-theme'),
              icon: Icons.dark_mode_outlined,
              label: s['themeAppRow'],
              value: profileThemeName(s, settings.themeMode),
              onTap: () => showProfileThemeSheet(context, settings),
            ),
            if (PushSettingsScreen.available())
              ProfilePushRow(key: const Key('settings-notifications'), service: PushService.active!, open: () => _openNotifications(context, s))
            else
              ProfileMenuRow(
                key: const Key('settings-notifications'),
                icon: Icons.notifications_outlined,
                label: s['notificationsTitle'],
                subtitle: s['notificationsSubtitle'],
                onTap: () => _openNotifications(context, s),
              ),
            ProfileMenuRow(
              key: const Key('settings-about'),
              icon: Icons.info_outline,
              label: s['aboutApp'],
              subtitle: _versionValue(s),
              onTap: () => showProfileAbout(context),
            ),
            ProfileSignOutButton(
              key: const Key('settings-sign-out'),
              label: s['signOut'],
              icon: ZV31Glyph.logout,
              onTap: () => _signOut(context),
            ),
          ],
        ),
      ),
    );
  }
}
