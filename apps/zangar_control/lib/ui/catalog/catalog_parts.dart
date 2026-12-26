import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import '../control_palette.dart';

const catViolet = controlViolet;

/// White rounded table surface with a tinted header row (ref 106 / 102 composition).
class CatalogTableCard extends StatelessWidget {
  const CatalogTableCard({super.key, required this.header, required this.rows});
  final Widget header;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: scheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: catViolet.withValues(alpha: 0.05),
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
            child: header,
          ),
          for (final r in rows) ...[Divider(height: 1, color: scheme.outlineVariant), r],
        ],
      ),
    );
  }
}

Widget catalogHead(BuildContext context, String text, int flex, {VoidCallback? onSort, bool? ascending, Key? key}) {
  final muted = ZangarColors.of(context).muted;
  final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: muted, fontWeight: FontWeight.w700);
  final label = Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
  if (onSort == null) return Expanded(flex: flex, child: label);
  return Expanded(
    flex: flex,
    child: InkWell(
      key: key,
      onTap: onSort,
      child: Row(
        children: [
          Flexible(child: label),
          const SizedBox(width: 2),
          Icon(
            ascending == null ? Icons.unfold_more : (ascending ? Icons.arrow_upward : Icons.arrow_downward),
            size: 15,
            color: ascending == null ? muted : catViolet,
          ),
        ],
      ),
    ),
  );
}

Widget catalogPill(BuildContext context, String text) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(color: catViolet.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
  child: Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: catViolet, fontWeight: FontWeight.w600),
  ),
);

/// Outlined filter field opening a menu; unlike a DropdownButton it never overflows a narrow box.
class CatalogFilter extends StatelessWidget {
  const CatalogFilter({super.key, required this.value, required this.options, required this.onSelected});

  /// Value to label, in menu order.
  final Map<String, String> options;
  final String value;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      tooltip: '',
      initialValue: value,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      itemBuilder: (_) => [for (final e in options.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            Expanded(child: Text(options[value] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis)),
            const Icon(Icons.expand_more, size: 18),
          ],
        ),
      ),
    );
  }
}
