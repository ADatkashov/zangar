import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../config.dart';
import '../ui/strings.dart';
import 'app_settings.dart';
import 'profile_green_scaffold.dart';

/// Language and theme (frames 127:203959, 127:203975): radio rows; the choice is applied only on confirm.
class ProfileChoiceScreen<T> extends StatefulWidget {
  const ProfileChoiceScreen({
    super.key,
    required this.title,
    required this.hint,
    required this.options,
    required this.current,
    required this.onConfirm,
    required this.confirmKey,
    this.confirmLabel = 'confirm',
  });

  final String title;
  final String hint;
  final List<(T, String, Key)> options;
  final T current;
  final void Function(T) onConfirm;
  final Key confirmKey;

  /// Strings key of the confirm button label (ref 71 «Подтвердить», ref 72 «Сохранить»).
  final String confirmLabel;

  @override
  State<ProfileChoiceScreen<T>> createState() => _ProfileChoiceScreenState<T>();
}

class _ProfileChoiceScreenState<T> extends State<ProfileChoiceScreen<T>> {
  late T _picked = widget.current;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return ProfileGreenScaffold(
      title: widget.title,
      subtitle: widget.hint,
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
        children: [
          for (final o in widget.options)
            // The radio glyph is the only visual cue of the choice.
            Semantics(
              button: true,
              inMutuallyExclusiveGroup: true,
              checked: _picked == o.$1,
              child: InkWell(
                key: o.$3,
                onTap: () => setState(() => _picked = o.$1),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: ZSpace.sm),
                    child: Row(
                      children: [
                        Expanded(child: Text(o.$2, style: ZV31Text.bodyStrong.copyWith(color: z.ink))),
                        Icon(
                          _picked == o.$1 ? Icons.radio_button_checked : Icons.radio_button_off,
                          color: _picked == o.$1 ? z.primary : z.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottom: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            key: widget.confirmKey,
            onPressed: () {
              widget.onConfirm(_picked);
              Navigator.of(context).pop();
            },
            child: Text(s[widget.confirmLabel]),
          ),
        ),
      ),
    );
  }
}

/// Language screen (ref 71); applies on [Подтвердить].
Future<void> showProfileLanguageSheet(
  BuildContext context,
  AppSettings settings,
) {
  final s = Strings.of(context);
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ProfileChoiceScreen<String>(
        title: s['languageScreenTitle'],
        hint: s['languageHint'],
        current: s.lang,
        confirmKey: const Key('lang-confirm'),
        onConfirm: settings.setLanguage,
        options: const [
          ('kk', 'Қазақша', Key('lang-opt-kk')),
          ('ru', 'Русский', Key('lang-opt-ru')),
          ('en', 'English', Key('lang-opt-en')),
        ],
      ),
    ),
  );
}

/// Theme screen (ref 72); applies on [Подтвердить].
Future<void> showProfileThemeSheet(BuildContext context, AppSettings settings) {
  final s = Strings.of(context);
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ProfileChoiceScreen<ThemeMode>(
        title: s['themeScreenTitle'],
        hint: s['themeHint'],
        current: settings.themeMode,
        confirmKey: const Key('theme-confirm'),
        confirmLabel: 'saveBtn',
        onConfirm: settings.setTheme,
        options: [
          (ThemeMode.system, s['themeSystem'], const Key('theme-opt-system')),
          (ThemeMode.light, s['themeLight'], const Key('theme-opt-light')),
          (ThemeMode.dark, s['themeDark'], const Key('theme-opt-dark')),
        ],
      ),
    ),
  );
}

/// About dialog with the app version.
Future<void> showProfileAbout(BuildContext context) async {
  final s = Strings.of(context);
  const version = AppConfig.version;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      key: const Key('about-dialog'),
      title: Text(s['aboutApp']),
      content: Text(
        '${s['versionLabel'].replaceAll('{v}', version)}\n\n${s['aboutBody']}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s['close']),
        ),
      ],
    ),
  );
}

/// Frame 127:203984: a dialog with a tinted «Выйти» and a quiet «Назад». Returns true when confirmed.
Future<bool> confirmProfileSignOut(BuildContext context) async {
  final s = Strings.of(context);
  final z = ZangarColors.of(context);
  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(s['logoutTitle'], style: ZV31Text.section.copyWith(color: z.ink)),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['logoutBody'], style: ZV31Text.body.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.lg),
          ProfileSignOutButton(
            key: const Key('logout-confirm'),
            label: s['logoutConfirm'],
            margin: EdgeInsets.zero,
            onTap: () => Navigator.pop(ctx, true),
          ),
          TextButton(
            key: const Key('logout-cancel'),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s['logoutBack']),
          ),
        ],
      ),
    ),
  );
  return yes == true;
}

/// The danger-tinted «Выйти» button of the settings, the profile and the confirmation.
class ProfileSignOutButton extends StatelessWidget {
  const ProfileSignOutButton({
    super.key,
    required this.label,
    required this.onTap,
    this.margin = const EdgeInsets.fromLTRB(20, ZSpace.md, 20, ZSpace.sm),
  });

  final String label;
  final VoidCallback onTap;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return Padding(
      padding: margin,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: z.danger.withValues(alpha: .1),
          foregroundColor: z.danger,
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

/// The language's own name, the same in every interface language.
String profileLanguageName(String lang) => switch (lang) {
  'kk' => 'Қазақша',
  'en' => 'English',
  _ => 'Русский',
};

String profileThemeName(Strings s, ThemeMode mode) => switch (mode) {
  ThemeMode.light => s['themeLight'],
  ThemeMode.dark => s['themeDark'],
  ThemeMode.system => s['themeSystem'],
};
