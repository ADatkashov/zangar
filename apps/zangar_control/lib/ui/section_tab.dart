import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'control_palette.dart';

/// Underlined section tab (Finance / Analytics top tabs). Exposes its selected
/// state to assistive tech and keeps a 48dp touch target.
class SectionTab extends StatelessWidget {
  const SectionTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  static const _violet = controlViolet;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final violet = Theme.of(context).tabBarTheme.labelColor ?? _violet;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.sm,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? violet : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            label,
            style: t.titleSmall?.copyWith(
              color: selected ? violet : ZangarColors.of(context).muted,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
