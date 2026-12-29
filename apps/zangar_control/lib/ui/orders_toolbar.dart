import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// Search of Control Design V2 with the list/map switch and the button that opens counters and extra filters.
class OrdersToolbar extends StatelessWidget {
  const OrdersToolbar({
    super.key,
    required this.search,
    required this.mapView,
    required this.onView,
    required this.filtersOpen,
    required this.onFilters,
    this.filtered = false,
  });

  /// Null on the map, which has its own filter panel.
  final Widget? search;
  final bool mapView;
  final ValueChanged<bool> onView;
  final bool filtersOpen;
  final VoidCallback onFilters;

  /// A filter is set: the button says so even while the panel is closed.
  final bool filtered;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    Widget view(String key, String label, bool map, IconData icon, IconData selected) => IconButton(
      key: Key(key),
      tooltip: s[label],
      isSelected: mapView == map,
      onPressed: () => onView(map),
      icon: Icon(icon),
      selectedIcon: Icon(selected),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xs),
      child: Row(
        children: [
          Expanded(child: search ?? const SizedBox.shrink()),
          if (!mapView)
            IconButton(
              key: const Key('orders-filters-toggle'),
              tooltip: s['ordFilters'],
              isSelected: filtersOpen,
              onPressed: onFilters,
              icon: Badge(isLabelVisible: filtered, child: const Icon(Icons.tune)),
            ),
          view('ord-view-list', 'ordViewList', false, Icons.view_list_outlined, Icons.view_list),
          view('ord-view-map', 'ordViewMap', true, Icons.map_outlined, Icons.map),
        ],
      ),
    );
  }
}

/// The opened panel of counters and filters; it scrolls instead of pushing the list off a short screen.
class OrdersMorePanel extends StatelessWidget {
  const OrdersMorePanel({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
    child: SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}
