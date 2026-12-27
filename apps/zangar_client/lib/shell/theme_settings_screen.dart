import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/ref_widgets.dart';
import '../ui/strings.dart';
import 'preference_widgets.dart';
import 'scope.dart';

/// Theme selection (ref 37, list variant): one large card per theme with a drawn
/// phone preview, name + description, radio; local selection applied by Save.
/// The multi-service preview tiles of ref 36 are a future vertical — out of scope.
class ThemeSettingsScreen extends StatefulWidget {
  const ThemeSettingsScreen({super.key});

  @override
  State<ThemeSettingsScreen> createState() => _ThemeSettingsScreenState();
}

class _ThemeSettingsScreenState extends State<ThemeSettingsScreen> {
  ThemeMode? _selected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _selected ??= ShellScope.of(context).settings.themeMode;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final settings = ShellScope.of(context).settings;
    final options = [
      (
        ThemeMode.light,
        s['themeLight'],
        s['themeDescLight'],
        const Key('theme-light'),
        false,
        false,
      ),
      (
        ThemeMode.dark,
        s['themeDark'],
        s['themeDescDark'],
        const Key('theme-dark'),
        true,
        false,
      ),
      (
        ThemeMode.system,
        s['themeSystem'],
        s['themeDescSystem'],
        const Key('theme-system'),
        false,
        true,
      ),
    ];
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            return ZHomeScale(
              unit: ZHomeScale.unitFor(box.maxWidth),
              child: Builder(
                builder: (context) {
                  final u = context.hpx;
                  return Column(
                    children: [
                      settingsHeader(context, s['theme']),
                      Expanded(
                        child: ListView(
                          key: const Key('theme-settings'),
                          padding: EdgeInsets.fromLTRB(
                            u(37),
                            u(16),
                            u(37),
                            u(32),
                          ),
                          children: [
                            Text(
                              s['themeIntro'],
                              textAlign: TextAlign.center,
                              style: zHomeText(
                                size: u(29),
                                color: c.hint,
                                height: 1.4,
                              ),
                            ),
                            SizedBox(height: u(36)),
                            for (final (mode, name, desc, key, dark, split)
                                in options) ...[
                              Semantics(
                                button: true,
                                selected: _selected == mode,
                                label: name,
                                child: InkWell(
                                  key: key,
                                  borderRadius: BorderRadius.circular(u(36)),
                                  onTap: () => setState(() => _selected = mode),
                                  child: Container(
                                    padding: EdgeInsets.all(u(28)),
                                    decoration: BoxDecoration(
                                      color: _selected == mode
                                          ? c.accent.withValues(alpha: 0.08)
                                          : c.card,
                                      borderRadius: BorderRadius.circular(
                                        u(36),
                                      ),
                                      border: Border.all(
                                        color: _selected == mode
                                            ? c.accent
                                            : c.cardBorder,
                                        width: _selected == mode ? 1.8 : 1.2,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        _ThemePreview(dark: dark, split: split),
                                        SizedBox(width: u(28)),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: zHomeText(
                                                  size: u(34),
                                                  weight: FontWeight.w800,
                                                  color: c.ink,
                                                ),
                                              ),
                                              SizedBox(height: u(8)),
                                              Text(
                                                desc,
                                                style: zHomeText(
                                                  size: u(28),
                                                  color: c.hint,
                                                  height: 1.35,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        preferenceRadioRing(
                                          context,
                                          _selected == mode,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: u(24)),
                            ],
                          ],
                        ),
                      ),
                      SafeArea(
                        top: false,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            u(37),
                            u(16),
                            u(37),
                            u(28),
                          ),
                          child: RefGradientButton(
                            buttonKey: const Key('theme-save'),
                            label: s['saveChoice'],
                            onPressed: _selected == null
                                ? null
                                : () {
                                    settings.setTheme(_selected!);
                                    Navigator.of(context).maybePop();
                                  },
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Mini phone preview of a theme (ref 37): sparkle mark + skeleton rows, light/dark/split.
class _ThemePreview extends StatelessWidget {
  const _ThemePreview({required this.dark, required this.split});

  final bool dark;
  final bool split;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final bar = dark ? const Color(0xFF3A3648) : const Color(0xFFE9E4F8);
    final decoration = split
        ? BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Colors.white,
                Colors.white,
                Color(0xFF14121F),
                Color(0xFF14121F),
              ],
              stops: [0, 0.5, 0.5, 1],
            ),
            borderRadius: BorderRadius.circular(u(28)),
            border: Border.all(color: const Color(0xFF14142B), width: 2),
          )
        : BoxDecoration(
            color: dark ? const Color(0xFF14121F) : Colors.white,
            borderRadius: BorderRadius.circular(u(28)),
            border: Border.all(color: const Color(0xFF14142B), width: 2),
          );
    return Container(
      width: u(150),
      height: u(230),
      padding: EdgeInsets.all(u(16)),
      decoration: decoration,
      child: Column(
        children: [
          ZangarSparkleMark(size: u(48)),
          SizedBox(height: u(18)),
          for (var i = 0; i < 3; i++) ...[
            Row(
              children: [
                Container(
                  width: u(24),
                  height: u(24),
                  decoration: BoxDecoration(
                    color: bar,
                    borderRadius: BorderRadius.circular(u(8)),
                  ),
                ),
                SizedBox(width: u(12)),
                Expanded(
                  child: Container(
                    height: u(17),
                    decoration: BoxDecoration(
                      color: bar,
                      borderRadius: BorderRadius.circular(u(9)),
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: u(22), color: bar),
              ],
            ),
            SizedBox(height: u(14)),
          ],
        ],
      ),
    );
  }
}
