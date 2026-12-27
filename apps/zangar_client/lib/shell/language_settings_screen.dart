import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/ref_widgets.dart';
import '../ui/strings.dart';
import 'preference_widgets.dart';
import 'scope.dart';

/// Language selection (ref 35): globe medallion, intro, one card per language with a
/// code tile (flags→letter tiles: deterministic without emoji fonts), native name +
/// subtitle, radio; local selection applied by the pinned Save button.
class LanguageSettingsScreen extends StatefulWidget {
  const LanguageSettingsScreen({super.key});

  @override
  State<LanguageSettingsScreen> createState() => _LanguageSettingsScreenState();
}

class _LanguageSettingsScreenState extends State<LanguageSettingsScreen> {
  static const _options = [
    ('kk', 'Қазақша', 'Қолданбаның тілі', Color(0xFF00AFCA)),
    ('ru', 'Русский', 'Язык приложения', Color(0xFFD52B1E)),
    ('en', 'English', 'App language', Color(0xFF3C3B6E)),
  ];

  String? _selected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _selected ??= Strings.of(context).sdkLocale;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final settings = ShellScope.of(context).settings;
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
                      settingsHeader(context, s['languageTitle']),
                      Expanded(
                        child: ListView(
                          key: const Key('language-settings'),
                          padding: EdgeInsets.fromLTRB(
                            u(37),
                            u(16),
                            u(37),
                            u(32),
                          ),
                          children: [
                            Center(
                              child: Container(
                                width: u(170),
                                height: u(170),
                                decoration: BoxDecoration(
                                  color: c.tile,
                                  borderRadius: BorderRadius.circular(u(48)),
                                ),
                                child: Icon(
                                  Icons.language_rounded,
                                  size: u(92),
                                  color: c.accent,
                                ),
                              ),
                            ),
                            SizedBox(height: u(32)),
                            Text(
                              s['langIntro'],
                              textAlign: TextAlign.center,
                              style: zHomeText(
                                size: u(29),
                                color: c.hint,
                                height: 1.4,
                              ),
                            ),
                            SizedBox(height: u(40)),
                            for (final (code, name, sub, tileColor)
                                in _options) ...[
                              Semantics(
                                button: true,
                                selected: _selected == code,
                                label: name,
                                child: InkWell(
                                  key: Key('set-lang-$code'),
                                  borderRadius: BorderRadius.circular(u(32)),
                                  onTap: () => setState(() => _selected = code),
                                  child: Container(
                                    padding: EdgeInsets.all(u(28)),
                                    decoration: BoxDecoration(
                                      color: _selected == code
                                          ? c.accent.withValues(alpha: 0.08)
                                          : c.card,
                                      borderRadius: BorderRadius.circular(
                                        u(32),
                                      ),
                                      border: Border.all(
                                        color: _selected == code
                                            ? c.accent
                                            : c.cardBorder,
                                        width: _selected == code ? 1.8 : 1.2,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: u(96),
                                          height: u(72),
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: tileColor,
                                            borderRadius: BorderRadius.circular(
                                              u(16),
                                            ),
                                          ),
                                          child: Text(
                                            code.toUpperCase(),
                                            style: zHomeText(
                                              size: u(30),
                                              weight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: u(24)),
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
                                                  size: u(32),
                                                  weight: FontWeight.w800,
                                                  color: c.ink,
                                                ),
                                              ),
                                              SizedBox(height: u(4)),
                                              Text(
                                                sub,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: zHomeText(
                                                  size: u(27),
                                                  color: c.hint,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        preferenceRadioRing(
                                          context,
                                          _selected == code,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: u(22)),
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
                            buttonKey: const Key('language-save'),
                            label: s['saveChoice'],
                            onPressed: _selected == null
                                ? null
                                : () {
                                    settings.setLanguage(_selected!);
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
