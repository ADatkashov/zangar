import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../ui/strings.dart';
import 'preference_widgets.dart';
import 'scope.dart';

/// Language selection (V3.1 127:104363): each language by its own name; the choice is applied by «Сохранить».
class LanguageSettingsScreen extends StatefulWidget {
  const LanguageSettingsScreen({super.key});

  @override
  State<LanguageSettingsScreen> createState() => _LanguageSettingsScreenState();
}

class _LanguageSettingsScreenState extends State<LanguageSettingsScreen> {
  static const _options = [('ru', 'Русский'), ('kk', 'Қазақша'), ('en', 'English')];

  String? _selected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _selected ??= Strings.of(context).sdkLocale;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final settings = ShellScope.of(context).settings;
    return AccountPage(
      listKey: const Key('language-settings'),
      title: s['languageTitle'],
      backLabel: s['detailsBack'],
      footer: FilledButton(
        key: const Key('language-save'),
        onPressed: _selected == null
            ? null
            : () {
                settings.setLanguage(_selected!);
                Navigator.of(context).maybePop();
              },
        child: Text(s['saveChoice']),
      ),
      children: [
        AccountTheme(builder: (context) => Text(s['langIntro'], style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted))),
        for (final (i, (code, name)) in _options.indexed)
          AccountTheme(builder: (_) => ChoiceRow(key: Key('set-lang-$code'), title: name, selected: _selected == code, divider: i < _options.length - 1, onTap: () => setState(() => _selected = code))),
      ],
    );
  }
}
