import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

export 'control_palette.dart' show controlViolet;

/// One tab of [UnderlineTabs]; a null [count] draws no badge, [alert] paints it red.
class TabItem {
  const TabItem(this.id, this.label, {this.count, this.alert = false});
  final String id;
  final String label;
  final int? count;
  final bool alert;
}

/// The segment chips of Control Design V2: pills, the selected one filled, with an optional count. Scrolls when narrow.
class UnderlineTabs extends StatelessWidget {
  const UnderlineTabs({super.key, required this.items, required this.selected, required this.onSelect, this.keyPrefix = 'tab-'});
  final List<TabItem> items;
  final String selected;
  final ValueChanged<String> onSelect;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (final item in items) _tab(context, item, z)],
      ),
    );
  }

  Widget _tab(BuildContext context, TabItem item, ZangarColors z) {
    final active = item.id == selected;
    final scheme = Theme.of(context).colorScheme;
    final color = active ? scheme.onPrimary : (item.alert ? z.danger : z.ink);
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w700);
    return Semantics(
      button: true,
      selected: active,
      label: item.count == null ? item.label : '${item.label} (${item.count})',
      excludeSemantics: true,
      child: InkWell(
        key: Key('$keyPrefix${item.id}'),
        borderRadius: BorderRadius.circular(999),
        onTap: () => onSelect(item.id),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            widthFactor: 1,
            child: Container(
              margin: const EdgeInsets.only(right: ZSpace.sm),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: active ? scheme.primary : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: active ? scheme.primary : z.outline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(item.label, style: style),
                  if (item.count != null) ...[const SizedBox(width: 6), Text('${item.count}', style: style)],
                ],
              ),
            ),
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
