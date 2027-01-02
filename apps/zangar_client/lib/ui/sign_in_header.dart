import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// The language chip of the welcome screen: a globe, the language code and a chevron.
class LanguageChip extends StatelessWidget {
  const LanguageChip({super.key, required this.code});
  final String code;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
      child: Center(
        widthFactor: 1,
        child: DecoratedBox(
          decoration: ShapeDecoration(color: z.surfaceAlt, shape: const StadiumBorder()),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.language_rounded, size: 16, color: z.ink),
              const SizedBox(width: 4),
              Text(code.toUpperCase(), textScaler: TextScaler.noScaling, style: ZV31Text.caption.copyWith(color: z.ink)),
              ZV31Icon(ZV31Glyph.chevronDown, size: 16, color: z.ink),
            ]),
          ),
        ),
      ),
    );
  }
}
