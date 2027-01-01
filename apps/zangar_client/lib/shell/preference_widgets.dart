import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

/// One option of a single choice (V3.1 language and theme, 127:104363 / 127:104384): title, optional line under it
/// and a radio ring, divided from the next one. The choice is local until «Сохранить».
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({super.key, required this.title, required this.selected, required this.onTap, this.subtitle, this.divider = true});
  final String title;
  final String? subtitle;
  final bool selected;
  final bool divider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 65),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: divider ? BoxDecoration(border: Border(bottom: BorderSide(color: z.divider))) : null,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
            ),
            const SizedBox(width: 12),
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? z.primary : null, border: selected ? null : Border.all(color: z.controlBorder, width: 2)),
              child: selected ? Container(width: 10, height: 10, decoration: BoxDecoration(color: z.onPrimary, shape: BoxShape.circle)) : null,
            ),
            const SizedBox(width: 12),
          ]),
        ),
      ),
    );
  }
}
