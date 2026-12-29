import 'package:material_ui/material_ui.dart';

import 'strings.dart';
import 'v2_list.dart';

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
    return V2SearchRow(
      search: search ?? const SizedBox.shrink(),
      toggleKey: const Key('orders-filters-toggle'),
      open: filtersOpen,
      onToggle: mapView ? null : onFilters,
      filtered: filtered,
      trailing: [
        view('ord-view-list', 'ordViewList', false, Icons.view_list_outlined, Icons.view_list),
        view('ord-view-map', 'ordViewMap', true, Icons.map_outlined, Icons.map),
      ],
    );
  }
}
