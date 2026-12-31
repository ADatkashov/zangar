import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_push/zangar_push.dart';

import '../config.dart';
import '../ui/notifications_screen.dart';
import '../ui/strings.dart';
import '../jobs/jobs_api.dart';
import 'app_settings.dart';
import '../ui/v2.dart';
import 'profile_sheets.dart';
import 'profile_widgets.dart';
import 'profile_green_scaffold.dart';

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

  void _openNotifications(BuildContext context, Strings s) {
    final Widget screen = PushSettingsScreen.available()
        ? PushSettingsScreen(service: PushService.active!, languageCode: s.lang)
        : ProNotificationsScreen(
            load: api.notifications,
            markRead: api.markNotificationsRead,
            api: api,
          );
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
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
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return ProfileGreenScaffold(
      title: s['appSettingsTitle'],
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          key: const Key('app-settings'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            ProfileMenuCard(
              children: [
                ProfileMenuRow(
                  key: const Key('settings-notifications'),
                  verticalPadding: 16,
                  icon: Icons.notifications_outlined,
                  label: s['notificationsTitle'],
                  subtitle: s['notificationsSubtitle'],
                  onTap: () => _openNotifications(context, s),
                ),
                if (AccountMarketingScreen.available())
                  ProfileMenuRow(
                    key: const Key('settings-marketing'),
                    verticalPadding: 16,
                    icon: Icons.campaign_outlined,
                    label: marketingConsentTitle(s.lang),
                    subtitle: marketingConsentSubtitle(s.lang),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => AccountMarketingScreen.of(PushService.active!, languageCode: s.lang))),
                  ),
              ],
            ),
            const SizedBox(height: ZSpace.md),
            ProfileMenuCard(
              children: [
                ProfileMenuRow(
                  key: const Key('settings-language'),
                  verticalPadding: 12,
                  icon: Icons.language_rounded,
                  label: s['language'],
                  value: switch (s.lang) {
                    'kk' => 'Қазақша',
                    'en' => 'English',
                    _ => 'Русский',
                  },
                  onTap: () => showProfileLanguageSheet(context, settings),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.sm),
            ProfileMenuCard(
              children: [
                ProfileMenuRow(
                  key: const Key('settings-theme'),
                  verticalPadding: 12,
                  icon: Icons.dark_mode_outlined,
                  label: s['themeRow'],
                  value: switch (settings.themeMode) {
                    ThemeMode.light => s['themeLight'],
                    ThemeMode.dark => s['themeDark'],
                    ThemeMode.system => s['themeSystem'],
                  },
                  onTap: () => showProfileThemeSheet(context, settings),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.sm),
            ProfileMenuCard(
              children: [
                ListTileTheme.merge(
                  iconColor: z.ink.withValues(alpha: 0.6),
                  horizontalTitleGap: 12,
                  titleTextStyle: t.bodyMedium?.copyWith(fontSize: 14.5, fontWeight: FontWeight.w600, color: z.ink),
                  subtitleTextStyle: t.bodySmall?.copyWith(fontSize: 12, color: z.muted),
                  child: const NavigatorPreferenceTile(
                    contentPadding: EdgeInsets.symmetric(horizontal: 14),
                    leading: V2IconTile(Icons.navigation_outlined),
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.md),
            ProfileMenuCard(
              children: [
                ProfileMenuRow(
                  key: const Key('settings-about'),
                  verticalPadding: 10,
                  icon: Icons.info_outline,
                  label: s['aboutApp'],
                  value: _versionValue(s),
                  onTap: () => showProfileAbout(context),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.lg),
            Material(
              color: z.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                key: const Key('settings-sign-out'),
                borderRadius: BorderRadius.circular(16),
                onTap: () => _signOut(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.logout, color: z.primary, size: 22),
                      const SizedBox(width: ZSpace.sm),
                      Flexible(
                        child: Text(
                          s['signOutAccount'],
                          style: t.titleMedium?.copyWith(
                            color: z.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
