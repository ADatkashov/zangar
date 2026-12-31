import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

class QueueFilterPill extends StatelessWidget {
  const QueueFilterPill({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final String label;
  /// Null for tabs shown without a figure.
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final fg = selected ? z.primary : z.ink;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? z.primaryContainer : z.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: selected ? z.primary : z.outline),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              child: Text.rich(
                TextSpan(
                  text: label,
                  children: [
                    if (count != null)
                      TextSpan(text: ' $count', style: TextStyle(color: selected ? fg : z.muted)),
                  ],
                ),
                style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
