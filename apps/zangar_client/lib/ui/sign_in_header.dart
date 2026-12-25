import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'ref_colors.dart';
import 'ref_widgets.dart';

/// Gem + wordmark at the top of the phone and code screens (references 26/27). The mark's artwork leaves air
/// inside its box, so the box is trimmed to sit as close to the wordmark as in the reference.
class SignInBrandHeader extends StatelessWidget {
  const SignInBrandHeader({super.key});

  @override
  Widget build(BuildContext context) => Column(children: [
        const SizedBox(height: 56, child: OverflowBox(maxHeight: 72, child: ZangarGemMark(size: 72))),
        Text('ZANGAR', textScaler: TextScaler.noScaling, style: refText(context, size: 28, weight: FontWeight.w800, color: ZHomeColors.of(context).ink, height: 1.1)),
      ]);
}

/// Compact language pill (the Client reference has no switcher of its own; the pre-auth welcome screen is shown once,
/// so this is the only place left to change the language before signing in). Tap target stays 48 dp.
class SignInLanguageSwitch extends StatelessWidget {
  const SignInLanguageSwitch({super.key, required this.current, required this.onChanged});
  final String current;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final h = ZHomeColors.of(context);
    return PopupMenuButton<String>(
      key: const Key('lang-menu'),
      tooltip: '',
      padding: EdgeInsets.zero,
      initialValue: current,
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final code in const ['ru', 'kk', 'en']) PopupMenuItem(key: Key('lang-$code'), value: code, child: Text(code.toUpperCase())),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Center(
          widthFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: h.card,
              borderRadius: BorderRadius.circular(17),
              boxShadow: [BoxShadow(color: refViolet.withValues(alpha: 0.10), blurRadius: 12, offset: const Offset(0, 3))],
            ),
            child: Padding(
              padding: const EdgeInsets.only(left: 10, right: 6),
              child: SizedBox(
                height: 34,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.language_rounded, size: 18, color: h.ink),
                  const SizedBox(width: 6),
                  Text(current.toUpperCase(), style: zHomeText(size: 14, weight: FontWeight.w700, color: h.ink)),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: h.ink),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
