import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../shell/app_settings.dart';
import '../shell/profile_green_scaffold.dart';
import '../shell/profile_sheets.dart';
import '../shell/profile_widgets.dart';
import '../ui/strings.dart' show Strings;
import 'strings.dart';
import 'v31.dart';
import 'workspaces.dart';

/// «Настройки»: language, theme, Beauty push, offers and sign-out. Figma V3.1 has no Beauty frame for it; it is drawn as
/// the Home Services «Настройки» (`127:203942`).
class BeautySettingsScreen extends StatelessWidget {
  const BeautySettingsScreen({super.key, required this.beauty, required this.settings, required this.onSignOut});
  final BeautyWorkspace beauty;
  final AppSettings settings;
  final VoidCallback onSignOut;

  Future<void> _signOut(BuildContext context) async {
    if (!await confirmProfileSignOut(context) || !context.mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    onSignOut();
  }

  @override
  Widget build(BuildContext context) => BeautyV31(
    child: ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final s = BeautyStrings.of(context);
        final shared = Strings.of(context);
        return ProfileGreenScaffold(
          title: s['settingsTitle'],
          body: ListView(
            padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
            children: [
              ProfileMenuRow(
                key: const Key('beauty-language'),
                icon: Icons.translate_rounded,
                label: s['language'],
                value: profileLanguageName(s.lang),
                onTap: () => showProfileLanguageSheet(context, settings),
              ),
              ProfileMenuRow(
                key: const Key('beauty-theme'),
                icon: Icons.dark_mode_outlined,
                label: s['theme'],
                value: profileThemeName(shared, settings.themeMode),
                onTap: () => showProfileThemeSheet(context, settings),
              ),
              if (PushSettingsScreen.available()) BeautyPushCard(beauty: beauty),
              if (AccountMarketingScreen.available())
                ProfileMenuRow(
                  key: const Key('beauty-marketing'),
                  icon: Icons.campaign_outlined,
                  label: marketingConsentTitle(s.lang),
                  subtitle: marketingConsentSubtitle(s.lang),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => AccountMarketingScreen.of(
                      PushService.active!,
                      languageCode: s.lang,
                      membership: () async => MarketingMembership('beauty', (await beauty.api.me()).city),
                    ),
                  )),
                ),
              ProfileSignOutButton(
                key: const Key('beauty-sign-out'),
                label: s['signOut'],
                icon: ZV31Glyph.logout,
                onTap: () => _signOut(context),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// The one notification preference the Beauty service has, and the OS permission when it is missing.
class BeautyPushCard extends StatefulWidget {
  const BeautyPushCard({super.key, required this.beauty});
  final BeautyWorkspace beauty;

  @override
  State<BeautyPushCard> createState() => _BeautyPushCardState();
}

class _BeautyPushCardState extends State<BeautyPushCard> {
  bool? _on;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final on = await widget.beauty.pushApi.pushEnabled(PushApp.pro);
      if (mounted) setState(() => _on = on);
    } on Object {
      // The card is not drawn without the server's value: no switch that lies.
    }
  }

  Future<void> _set(bool value) async {
    final before = _on;
    setState(() => _on = value);
    try {
      await widget.beauty.pushApi.setPushEnabled(PushApp.pro, value);
    } on Object {
      if (!mounted) return;
      setState(() => _on = before);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(BeautyStrings.of(context)['err_generic'])));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final on = _on;
    final service = PushService.active;
    if (on == null || service == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ZV31ToggleRow(key: const Key('beauty-push'), title: s['push'], subtitle: s['pushHint'], value: on, onChanged: _set),
          ValueListenableBuilder<PushStatus>(
            valueListenable: service.statusChanges,
            builder: (context, status, _) => status == PushStatus.permissionDenied
                ? TextButton(onPressed: service.enableOnDevice, child: Text(s['pushAllow']))
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
