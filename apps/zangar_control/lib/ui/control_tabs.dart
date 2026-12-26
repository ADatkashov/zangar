import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'control_palette.dart';

export 'control_palette.dart' show controlViolet;

/// One tab of [UnderlineTabs]; a null [count] draws no badge, [alert] paints it red.
class TabItem {
  const TabItem(this.id, this.label, {this.count, this.alert = false});
  final String id;
  final String label;
  final int? count;
  final bool alert;
}

/// Reference tab row (ref-062/121/142): violet underline on the selected tab and a count badge. Scrolls when narrow.
class UnderlineTabs extends StatelessWidget {
  const UnderlineTabs({super.key, required this.items, required this.selected, required this.onSelect, this.keyPrefix = 'tab-'});
  final List<TabItem> items;
  final String selected;
  final ValueChanged<String> onSelect;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: z.outline))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [for (final item in items) _tab(context, item, z)],
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, TabItem item, ZangarColors z) {
    final active = item.id == selected;
    final color = active ? controlViolet : z.muted;
    final badge = item.alert ? z.danger : controlViolet;
    return Semantics(
      button: true,
      selected: active,
      label: item.count == null ? item.label : '${item.label} (${item.count})',
      excludeSemantics: true,
      child: InkWell(
        key: Key('$keyPrefix${item.id}'),
        onTap: () => onSelect(item.id),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: active ? controlViolet : Colors.transparent, width: 2)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.label,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color, fontWeight: active ? FontWeight.w700 : FontWeight.w500),
              ),
              if (item.count != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: active || item.alert ? badge.withValues(alpha: 0.14) : z.muted.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${item.count}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: item.alert ? z.danger : color, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Page numbers around the current page (1 2 3 4 5 … last); [page] is 0-based and null marks a gap.
List<int?> pageWindow(int page, int pages) {
  if (pages <= 7) return [for (var i = 0; i < pages; i++) i];
  final start = (page - 2).clamp(0, pages - 5);
  return [
    if (start > 0) 0,
    if (start > 1) null,
    for (var i = start; i < start + 5; i++) i,
    if (start + 5 < pages - 1) null,
    if (start + 5 < pages) pages - 1,
  ];
}
