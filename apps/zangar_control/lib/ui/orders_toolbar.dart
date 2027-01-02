import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'order_v31.dart';
import 'strings.dart';

/// Top row of the orders screen (Figma 127:246210): filter chips, search and the list / map switch. On a narrow screen
/// (127:246322) the search takes the row and the filters open from it.
class OrdersToolbar extends StatelessWidget {
  const OrdersToolbar({
    super.key,
    required this.search,
    required this.mapView,
    required this.onView,
    required this.filtersOpen,
    required this.onFilters,
    this.filtered = false,
    this.toggleInSearch = false,
    this.chips,
    this.wideFilters = true,
    this.switchable = true,
  });

  /// Null on the map, which has its own filter panel.
  final Widget? search;
  final bool mapView;
  final ValueChanged<bool> onView;
  final bool filtersOpen;
  final VoidCallback onFilters;

  /// A filter is set: the button says so even while the panel is closed.
  final bool filtered;

  /// On a narrow screen the search field already carries the filter button.
  final bool toggleInSearch;

  /// Filter chips shown in the row on a wide screen.
  final Widget? chips;

  /// False where the wide row already shows every filter, so it needs no filter button.
  final bool wideFilters;

  /// False where the list / map switch is not offered.
  final bool switchable;

  @override
  Widget build(BuildContext context) => OrderV31Theme(builder: _bar);

  Widget _bar(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 880;
    final toggle = mapView || (narrow && toggleInSearch)
        ? null
        : IconButton(
            key: const Key('orders-filters-toggle'),
            tooltip: s['ordFilterStatus'],
            isSelected: filtersOpen,
            onPressed: onFilters,
            icon: Badge(
              isLabelVisible: filtered,
              smallSize: 8,
              child: ZV31Icon(ZV31Glyph.filter, size: 22, color: z.primary),
            ),
          );
    return LayoutBuilder(
      builder: (context, bounds) {
        if (bounds.maxWidth < 880) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(child: search ?? const SizedBox.shrink()),
                ?toggle,
                for (final (key, label, map, icon) in [
                  ('ord-view-list', 'ordViewList', false, Icons.view_list_outlined),
                  ('ord-view-map', 'ordViewMap', true, Icons.map_outlined),
                ])
                  if (switchable)
                    IconButton(
                    key: Key(key),
                    tooltip: s[label],
                    isSelected: mapView == map,
                    style: IconButton.styleFrom(backgroundColor: mapView == map ? z.primarySoft : null),
                    onPressed: () => onView(map),
                    icon: Icon(icon, color: mapView == map ? z.onPrimarySoft : z.inkMuted),
                  ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ?chips,
                    if (search != null) SizedBox(width: 300, child: search),
                    if (wideFilters) ?toggle,
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OrderSegmented31(
                segments: [('ord-view-list', s['ordViewList']), ('ord-view-map', s['ordViewMap'])],
                selected: mapView ? 1 : 0,
                onSelected: (i) => onView(i == 1),
              ),
            ],
          ),
        );
      },
    );
  }
}
