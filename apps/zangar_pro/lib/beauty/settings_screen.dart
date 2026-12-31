import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../shell/app_settings.dart';
import '../shell/profile_sheets.dart';
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'workspaces.dart';

/// Language, theme, security, Beauty push and sign-out.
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
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) {
      final s = BeautyStrings.of(context);
      return BeautyPage(
        title: s['settingsTitle'],
        body: BeautyList(
          children: [
            if (PushSettingsScreen.available()) ...[BeautyPushCard(beauty: beauty), const SizedBox(height: 8)],
            if (AccountMarketingScreen.available()) ...[
              V2Item(
                key: const Key('beauty-marketing'),
                icon: Icons.campaign_outlined,
                title: marketingConsentTitle(s.lang),
                subtitle: marketingConsentSubtitle(s.lang),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => AccountMarketingScreen.of(
                    PushService.active!,
                    languageCode: s.lang,
                    membership: () async => MarketingMembership('beauty', (await beauty.api.me()).city),
                  ),
                )),
              ),
            ],
            V2Item(
              key: const Key('beauty-language'),
              icon: Icons.language_rounded,
              title: s['language'],
              subtitle: switch (s.lang) {
                'kk' => 'Қазақша',
                'en' => 'English',
                _ => 'Русский',
              },
              onTap: () => showProfileLanguageSheet(context, settings),
            ),
            V2Item(
              key: const Key('beauty-theme'),
              icon: Icons.dark_mode_outlined,
              title: s['theme'],
              onTap: () => showProfileThemeSheet(context, settings),
            ),
            V2Item(
              key: const Key('beauty-sign-out'),
              icon: Icons.logout,
              title: s['signOut'],
              onTap: () => _signOut(context),
            ),
          ],
        ),
      );
    },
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
    final z = ZangarColors.of(context);
    final on = _on;
    final service = PushService.active;
    if (on == null || service == null) return const SizedBox.shrink();
    return V2Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['push'],
                        style: TextStyle(fontWeight: FontWeight.w700, color: z.ink),
                      ),
                      Text(s['pushHint'], style: TextStyle(fontSize: 13, color: z.muted)),
                    ],
                  ),
                ),
                Switch(key: const Key('beauty-push'), value: on, onChanged: _set),
              ],
            ),
          ),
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
