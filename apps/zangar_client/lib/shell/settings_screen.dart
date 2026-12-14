import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../config.dart';
import '../ui/strings.dart';
import '../ui/theme.dart';
import 'scope.dart';

/// Theme and language. Both apply immediately and are remembered on this phone.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});
  final AuthController controller;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final settings = ShellScope.of(context).settings;
    return Scaffold(
      appBar: AppBar(title: Text(s['settings'])),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          key: const Key('settings'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            Text(s['theme'], style: t.titleMedium),
            const SizedBox(height: ZSpace.sm),
            SegmentedButton<ThemeMode>(
              key: const Key('theme-choice'),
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
              key: const Key('language-choice'),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'kk', label: Text('Қазақша', key: Key('set-lang-kk'))),
                ButtonSegment(value: 'ru', label: Text('Русский', key: Key('set-lang-ru'))),
                ButtonSegment(value: 'en', label: Text('English', key: Key('set-lang-en'))),
              ],
              selected: {s.sdkLocale},
              onSelectionChanged: (v) => settings.setLanguage(v.first),
            ),
            const SizedBox(height: ZSpace.xl),
            if (AppConfig.environmentLabel.isNotEmpty)
              Text('${s['version']}: ${AppConfig.environmentLabel}', style: t.bodySmall),
          ],
        ),
      ),
    );
  }
}
