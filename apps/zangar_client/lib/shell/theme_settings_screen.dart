import 'package:material_ui/material_ui.dart';

import '../account/account_widgets.dart';
import '../ui/strings.dart';
import 'preference_widgets.dart';
import 'scope.dart';

/// Theme selection (V3.1 127:104384); the choice is applied by «Сохранить».
class ThemeSettingsScreen extends StatefulWidget {
  const ThemeSettingsScreen({super.key});

  @override
  State<ThemeSettingsScreen> createState() => _ThemeSettingsScreenState();
}

class _ThemeSettingsScreenState extends State<ThemeSettingsScreen> {
  static const _options = [
    (ThemeMode.light, 'themeLight', 'themeDescLight', Key('theme-light')),
    (ThemeMode.dark, 'themeDark', 'themeDescDark', Key('theme-dark')),
    (ThemeMode.system, 'themeSystem', 'themeDescSystem', Key('theme-system')),
  ];

  ThemeMode? _selected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _selected ??= ShellScope.of(context).settings.themeMode;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final settings = ShellScope.of(context).settings;
    return AccountPage(
      listKey: const Key('theme-settings'),
      title: s['theme'],
      backLabel: s['detailsBack'],
      footer: FilledButton(
        key: const Key('theme-save'),
        onPressed: _selected == null
            ? null
            : () {
                settings.setTheme(_selected!);
                Navigator.of(context).maybePop();
              },
        child: Text(s['saveChoice']),
      ),
      children: [
        for (final (i, (mode, title, description, key)) in _options.indexed)
          AccountTheme(builder: (_) => ChoiceRow(key: key, title: s[title], subtitle: s[description], selected: _selected == mode, divider: i < _options.length - 1, onTap: () => setState(() => _selected = mode))),
      ],
    );
  }
}
