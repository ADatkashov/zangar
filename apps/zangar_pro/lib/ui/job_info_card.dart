import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_chrome.dart';

/// One flat line of the reference fact cards (refs 29/31/33): icon, bold title,
/// value under it and an optional trailing control.
class JobInfoRow extends StatelessWidget {
  const JobInfoRow({super.key, required this.icon, required this.title, this.value, this.valueKey, this.trailing, this.onTap});
  final IconData icon;
  final String title;
  final String? value;
  final Key? valueKey;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: z.ink, height: 1.25)),
        if (value != null) Text(value!, key: valueKey, style: TextStyle(fontSize: 14, color: z.ink, height: 1.3)),
      ],
    );
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LayoutBuilder(
        builder: (context, box) {
          // Narrow widths or enlarged text drop the control under the text instead of clipping it.
          final stacked = box.maxWidth < 300 * MediaQuery.textScalerOf(context).scale(1);
          return Row(
            children: [
              Icon(icon, color: z.primary, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: stacked && trailing != null
                    ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [text, trailing!])
                    : text,
              ),
              if (!stacked && trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          );
        },
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: row),
    );
  }
}

/// White card with hairline-separated rows.
class JobInfoCard extends StatelessWidget {
  const JobInfoCard({super.key, required this.rows, this.dense = false});
  final bool dense;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return ZCard(
      padding: dense ? const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm) : const EdgeInsets.all(ZSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 9, color: z.outline.withValues(alpha: 0.55)),
            rows[i],
          ],
        ],
      ),
    );
  }
}

/// The tinted «На карте» chip of the fact rows.
class JobMapChip extends StatelessWidget {
  const JobMapChip({super.key, required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(12)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: z.primary, size: 18),
            const SizedBox(width: 6),
            Flexible(child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: z.primary))),
          ],
        ),
      ),
    );
  }
}
