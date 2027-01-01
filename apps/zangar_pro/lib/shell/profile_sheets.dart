import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../config.dart';
import '../ui/strings.dart';
import 'app_settings.dart';
import '../ui/pro_v31.dart';

/// `V3/SheetHeader` and radio rows (frames 127:203951, 127:203968): a tap applies the choice and closes the sheet.
Future<void> _showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required T current,
  required List<(T, String, Key)> options,
  required void Function(T) onPicked,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheet) => ProV31(
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ZV31SheetHeader(title: title, closeLabel: Strings.of(context)['close']),
            const SizedBox(height: ZSpace.sm),
            for (final o in options)
              ZV31ChoiceRow(
                key: o.$3,
                radio: true,
                title: o.$2,
                selected: o.$1 == current,
                onTap: () {
                  Navigator.of(sheet).pop();
                  onPicked(o.$1);
                },
              ),
          ],
        ),
      ),
    ),
  ),
);

Future<void> showProfileLanguageSheet(BuildContext context, AppSettings settings) {
  final s = Strings.of(context);
  return _showChoiceSheet<String>(
    context,
    title: s['language'],
    current: s.lang,
    onPicked: settings.setLanguage,
    options: const [
      ('kk', 'Қазақша', Key('lang-opt-kk')),
      ('ru', 'Русский', Key('lang-opt-ru')),
      ('en', 'English', Key('lang-opt-en')),
    ],
  );
}

Future<void> showProfileThemeSheet(BuildContext context, AppSettings settings) {
  final s = Strings.of(context);
  return _showChoiceSheet<ThemeMode>(
    context,
    title: s['themeSheetTitle'],
    current: settings.themeMode,
    onPicked: settings.setTheme,
    options: [
      (ThemeMode.system, s['themeSystem'], const Key('theme-opt-system')),
      (ThemeMode.light, s['themeLight'], const Key('theme-opt-light')),
      (ThemeMode.dark, s['themeDark'], const Key('theme-opt-dark')),
    ],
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
      content: Text('${s['versionLabel'].replaceAll('{v}', version)}\n\n${s['aboutBody']}'),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s['close']))],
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
    this.icon,
    this.margin = const EdgeInsets.fromLTRB(20, ZSpace.md, 20, ZSpace.sm),
  });

  final String label;
  final VoidCallback onTap;
  final ZV31Glyph? icon;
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
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon case final icon?) ...[ZV31Icon(icon, size: 20, color: z.danger), const SizedBox(width: 8)],
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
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
