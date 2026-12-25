import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'app_settings.dart';
import 'profile_green_scaffold.dart';
import '../ui/pro_palette.dart';

/// Refs 71/72: language and theme are full screens (title + hint, selectable
/// cards, [Подтвердить]); the choice is applied only on confirm.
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
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ProfileGreenScaffold(
      title: widget.title,
      subtitle: widget.hint,
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          for (final o in widget.options)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              // The radio glyph is the only visual cue of the choice.
              child: Semantics(
                button: true,
                inMutuallyExclusiveGroup: true,
                checked: _picked == o.$1,
                child: InkWell(
                key: o.$3,
                borderRadius: BorderRadius.circular(16),
                onTap: () => setState(() => _picked = o.$1),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _picked == o.$1
                          ? z.primary
                          : z.muted.withValues(alpha: 0.3),
                      width: _picked == o.$1 ? 2 : 1,
                    ),
                    color: _picked == o.$1
                        ? z.primary.withValues(alpha: 0.08)
                        : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          o.$2,
                          style: t.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Icon(
                        _picked == o.$1
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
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
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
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
          (ThemeMode.light, s['themeLight'], const Key('theme-opt-light')),
          (ThemeMode.dark, s['themeDark'], const Key('theme-opt-dark')),
          (ThemeMode.system, s['themeSystem'], const Key('theme-opt-system')),
        ],
      ),
    ),
  );
}

/// Build-time app version (`--dart-define=APP_VERSION`), shared by the profile list and settings.
const profileAppVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '1.1.0',
);

/// About dialog with the app version.
Future<void> showProfileAbout(BuildContext context) async {
  final s = Strings.of(context);
  const version = profileAppVersion;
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

/// Ref 80: sign-out is a bottom sheet (drag handle, close button, rose logout tile,
/// centered copy, red confirm + grey cancel), not a centered dialog. Returns true when confirmed.
Future<bool> confirmProfileSignOut(BuildContext context) async {
  final s = Strings.of(context);
  final z = ZangarColors.of(context);
  final t = Theme.of(context).textTheme;
  final dark = Theme.of(context).brightness == Brightness.dark;
  final yes = await showModalBottomSheet<bool>(
    context: context,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: z.outline,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                key: const Key('logout-close'),
                tooltip: s['close'],
                onPressed: () => Navigator.pop(ctx, false),
                icon: const Icon(Icons.close),
              ),
            ),
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: dark
                      ? ProPalette.dangerTintDark
                      : ProPalette.dangerTintLight,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(Icons.logout, color: z.danger, size: 30),
              ),
            ),
            const SizedBox(height: ZSpace.md),
            Text(
              s['logoutTitle'],
              textAlign: TextAlign.center,
              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: ZSpace.sm),
            Text(
              s['logoutBody'],
              textAlign: TextAlign.center,
              style: t.bodyMedium?.copyWith(color: z.muted),
            ),
            const SizedBox(height: ZSpace.lg),
            FilledButton(
              key: const Key('logout-confirm'),
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: z.danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(s['logoutConfirm']),
            ),
            const SizedBox(height: ZSpace.sm),
            FilledButton(
              key: const Key('logout-cancel'),
              onPressed: () => Navigator.pop(ctx, false),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: z.card,
                foregroundColor: z.ink,
                side: BorderSide(color: z.outline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(s['cancelAction']),
            ),
          ],
        ),
      ),
    ),
  );
  return yes == true;
}
