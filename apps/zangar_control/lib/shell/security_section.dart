import 'package:material_ui/material_ui.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';
import 'package:zangar_observability/zangar_observability.dart' show DiagnosticsSetting;
import 'package:zangar_push/zangar_push.dart';

import '../account/account_security_api.dart';
import '../admin/access_scope.dart';
import '../ui/localization/admin_strings.dart';
import '../ui/localization/settings_v31_loc.dart';
import '../ui/settings/settings_common.dart' show settingsPhone;
import '../ui/settings/v31_parts.dart';
import '../ui/strings.dart';
import 'app_settings.dart';
import 'profile_screen.dart' show DevicePushCard;
import 'security_card.dart';

/// The operator's own account security (Figma 127:247589): active sessions and sign-in methods, beside the account,
/// the interface choices and sign-out.
class SecuritySection extends StatelessWidget {
  const SecuritySection({super.key, required this.api, this.settings, this.onSignOut});
  final AccountSecurityApi api;
  final AppSettings? settings;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    return Scaffold(
      backgroundColor: ZV31.of(context).bg,
      body: LayoutBuilder(
        builder: (context, box) {
          final split = v31Split(context, box.maxWidth);
          final pad = EdgeInsets.all(box.maxWidth < 600 ? ZSpace.md : ZSpace.lg);
          final cards = SecurityCard(api: api);
          if (!split) {
            return ListView(key: const Key('security-list'), padding: pad, children: [cards, const SizedBox(height: 12), _panel(context, fill: false)]);
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  key: const Key('security-list'),
                  padding: pad.copyWith(right: ZSpace.md),
                  children: [cards],
                ),
              ),
              SizedBox(
                width: v31SideWidth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: ZSpace.lg),
                  child: _panel(context, fill: true),
                ),
              ),
              const SizedBox(width: ZSpace.lg),
            ],
          );
        },
      ),
    );
  }

  /// The caller is known only by role: `/control/me` carries no name.
  Widget _panel(BuildContext context, {required bool fill}) {
    final s = Strings.of(context);
    final own = SettingsV31Strings.of(context);
    final z = ZV31.of(context);
    final role = AccessScope.maybeOf(context)?.me?.role;
    final settings = this.settings;
    final head = <Widget>[
      Row(
        spacing: 12,
        children: [
          const V31IconTile(Icons.admin_panel_settings_outlined),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['account'], style: ZV31Text.title.copyWith(color: z.ink)),
                if (role != null) Text(AdminStrings.of(context).role(role), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ],
            ),
          ),
        ],
      ),
      // On a phone the Settings frame has only the platform pages, so the device choices live here.
      if (!fill && settingsPhone(context)) ...[
        if (MapsScope.of(context).supported.isNotEmpty) const NavigatorPreferenceTile(contentPadding: EdgeInsets.zero),
        if (PushSettingsScreen.available()) const DevicePushCard(),
        const DiagnosticsSetting(),
        const AppLockSetting(padding: EdgeInsets.only(top: ZSpace.md)),
      ],
      if (settings != null)
        ListenableBuilder(
          listenable: settings,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              V31Heading(own['interface']),
              Text(s['language'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              const SizedBox(height: 4),
              V31Segments<String>(
                segments: const [('ru', 'RU', Key('sec-lang-ru')), ('kk', 'KK', Key('sec-lang-kk')), ('en', 'EN', Key('sec-lang-en'))],
                selected: s.lang,
                onSelected: settings.setLanguage,
              ),
              const SizedBox(height: 12),
              Text(s['theme'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              const SizedBox(height: 4),
              V31Segments<ThemeMode>(
                segments: [
                  (ThemeMode.light, s['themeLight'], const Key('sec-theme-light')),
                  (ThemeMode.dark, s['themeDark'], const Key('sec-theme-dark')),
                  (ThemeMode.system, own['system'], const Key('sec-theme-system')),
                ],
                selected: settings.themeMode,
                onSelected: settings.setTheme,
              ),
            ],
          ),
        ),
    ];
    final signOut = onSignOut == null
        ? null
        : OutlinedButton.icon(
            key: const Key('sec-sign-out'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: onSignOut,
            icon: const Icon(Icons.logout),
            label: Text(s['signOut']),
          );
    return V31Pane(
      key: const Key('sec-panel'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (fill)
            Expanded(
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: head),
              ),
            )
          else
            ...head,
          if (signOut != null) ...[const SizedBox(height: 12), signOut],
        ],
      ),
    );
  }
}
