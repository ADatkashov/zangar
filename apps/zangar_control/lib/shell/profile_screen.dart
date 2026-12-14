import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../config.dart';
import '../ui/strings.dart';
import 'app_settings.dart';

/// Account, theme, language, help and sign-out. Shows no tokens and no personal data.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.settings, required this.onSignOut});
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['tabProfile'])),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          key: const Key('profile'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            ZCard(
              child: Row(children: [
                CircleAvatar(radius: 26, backgroundColor: z.primaryContainer, child: Icon(Icons.admin_panel_settings_outlined, color: z.onPrimaryContainer)),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s['account'], key: const Key('account'), style: t.titleMedium),
                    Text(s['signedInBody'], style: t.bodyMedium?.copyWith(color: z.muted)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: ZSpace.lg),
            Text(s['theme'], style: t.titleMedium),
            const SizedBox(height: ZSpace.sm),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: ThemeMode.system, label: Text(s['themeSystem'], key: const Key('theme-system'))),
                ButtonSegment(value: ThemeMode.light, label: Text(s['themeLight'], key: const Key('theme-light'))),
                ButtonSegment(value: ThemeMode.dark, label: Text(s['themeDark'], key: const Key('theme-dark'))),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (v) => settings.setTheme(v.first),
            ),
            const SizedBox(height: ZSpace.lg),
            Text(s['language'], style: t.titleMedium),
            const SizedBox(height: ZSpace.sm),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'kk', label: Text('Қазақша', key: Key('set-lang-kk'))),
                ButtonSegment(value: 'ru', label: Text('Русский', key: Key('set-lang-ru'))),
                ButtonSegment(value: 'en', label: Text('English', key: Key('set-lang-en'))),
              ],
              selected: {s.lang},
              onSelectionChanged: (v) => settings.setLanguage(v.first),
            ),
            const SizedBox(height: ZSpace.lg),
            ZCard(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline, color: z.muted),
                const SizedBox(width: ZSpace.md),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['supportTitle'], style: t.titleMedium),
                  Text(s['supportBody'], key: const Key('support-body')),
                ])),
              ]),
            ),
            const SizedBox(height: ZSpace.lg),
            FilledButton(key: const Key('sign-out'), onPressed: onSignOut, child: Text(s['signOut'])),
            const SizedBox(height: ZSpace.lg),
            if (AppConfig.environmentLabel.isNotEmpty)
              Text('${s['environment']}: ${AppConfig.environmentLabel}', style: t.bodySmall),
          ],
        ),
      ),
    );
  }
}
