import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_phone_signin/zangar_phone_signin.dart';
import 'package:zangar_push/zangar_push.dart';

import '../config.dart';
import '../ui/strings.dart';
import '../ui/support_dialog.dart';
import '../ui/v31_company_kit.dart';
import '../ui/v31_work_theme.dart';
import 'app_settings.dart';
import 'security_screen.dart';

/// V3.1 «Настройки» (BZ-V3-132): theme, language, device preferences, help and sign-out.
class AppSettingsScreen extends StatelessWidget {
  const AppSettingsScreen(
      {super.key, required this.settings, required this.onSignOut, this.openPush, this.openSupport, this.membership});
  final AppSettings settings;
  final VoidCallback onSignOut;

  /// Set by the salon workspace: its own push and support pages, and its membership for a marketing consent.
  final void Function(BuildContext context)? openPush;
  final void Function(BuildContext context)? openSupport;
  final Future<MarketingMembership?> Function()? membership;

  static const _themes = [ThemeMode.system, ThemeMode.light, ThemeMode.dark];
  static const _languages = ['kk', 'ru', 'en'];

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: ListenableBuilder(listenable: settings, builder: (context, _) => Builder(builder: _page)),
  );

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final security = securityOpener(context);
    void push(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

    Widget row(String key, IconData icon, String title, VoidCallback onTap) =>
        ZV31ListRow(key: Key(key), title: title, leading: V31Tile(icon), onTap: onTap);

    final rows = <Widget>[
      ListTileTheme.merge(
        titleTextStyle: ZV31Text.subtitle.copyWith(color: z.ink),
        subtitleTextStyle: ZV31Text.caption.copyWith(color: z.inkMuted),
        iconColor: z.inkMuted,
        horizontalTitleGap: 12,
        child: const NavigatorPreferenceTile(contentPadding: EdgeInsets.symmetric(vertical: 9), leading: V31Tile(Icons.location_on_outlined)),
      ),
      if (openPush != null || PushSettingsScreen.available())
        row('open-notification-settings', Icons.notifications_outlined, pushSettingsTitle(s.lang),
            () => openPush != null
                ? openPush!(context)
                : push(PushSettingsScreen(service: PushService.active!, languageCode: s.lang))),
      if (AccountMarketingScreen.available())
        row('open-marketing-consent', Icons.mark_email_unread_outlined, marketingConsentTitle(s.lang),
            () => push(AccountMarketingScreen.of(PushService.active!, languageCode: s.lang, membership: membership))),
      if (security != null) row('open-security', Icons.lock_outline, passkeyText(context, 'security'), security),
      row('open-support', Icons.help_outline, s['helpSupport'],
          () => openSupport != null ? openSupport!(context) : showSupportDialog(context)),
    ];

    return V31Page(
      title: s['settingsTitle'],
      backLabel: s['back'],
      footer: OutlinedButton.icon(
        key: const Key('sign-out'),
        onPressed: onSignOut,
        style: OutlinedButton.styleFrom(foregroundColor: z.ink),
        icon: const Icon(Icons.logout),
        label: Text(s['signOut']),
      ),
      body: ListView(
        key: const Key('app-settings'),
        padding: const EdgeInsets.fromLTRB(v31Gutter, 0, v31Gutter, 24),
        children: [
          V31Heading(s['theme']),
          V31Segments(
            labels: [s['themeSystemShort'], s['themeLight'], s['themeDark']],
            keys: const [Key('theme-system'), Key('theme-light'), Key('theme-dark')],
            selected: _themes.indexOf(settings.themeMode),
            onSelected: (i) => settings.setTheme(_themes[i]),
          ),
          V31Heading(s['language']),
          V31Segments(
            labels: const ['Қазақша', 'Русский', 'English'],
            keys: const [Key('set-lang-kk'), Key('set-lang-ru'), Key('set-lang-en')],
            selected: _languages.indexOf(s.lang),
            onSelected: (i) => settings.setLanguage(_languages[i]),
          ),
          const SizedBox(height: 8),
          for (final (i, child) in rows.indexed) ...[if (i > 0) const Divider(), child],
          const SizedBox(height: 8),
          if (AppConfig.environmentLabel.isNotEmpty) V31Note('${s['environment']}: ${AppConfig.environmentLabel}'),
        ],
      ),
    );
  }
}
