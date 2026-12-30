import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../verticals/vertical_module.dart';
import '../verticals/verticals_api.dart' show Vertical;
import 'orders_models.dart';

/// The visits of the directions that pass the [filter] (null: all).
List<VerticalOrder> verticalOrders(BuildContext context, VerticalRegistry registry, OrdersTab tab, String? filter) => [
      for (final m in registry.modules)
        if (filter == null || filter == m.code) ...m.orders(context, tab),
    ];

bool verticalLoading(VerticalRegistry registry, String? filter) => registry.modules.any((m) => m.code == filter && m.ordersLoading);

bool verticalFailed(VerticalRegistry registry, String? filter) =>
    registry.modules.any((m) => (filter == null || filter == m.code) && m.ordersFailed);

/// «Show more» for the directions under [filter] that hold older visits.
List<Widget> verticalMore(VerticalRegistry registry, String? filter, String label) => [
      for (final m in registry.modules)
        if ((filter == null || filter == m.code) && m.hasMoreOrders)
          Center(child: TextButton(key: Key('orders-more-${m.code}'), onPressed: m.loadMoreOrders, child: Text(label))),
    ];

/// Home services alone keep the server's order; mixed lists are ordered by visit time (soonest first while
/// active, latest first in history).
List<Widget> mergeOrders(OrdersTab tab, List<VerticalOrder> home, List<VerticalOrder> other) {
  final all = [...home, ...other];
  if (other.isNotEmpty) all.sort((a, b) => tab == OrdersTab.active ? a.at.compareTo(b.at) : b.at.compareTo(a.at));
  return [for (final o in all) o.card];
}

/// «Все / Дом и ремонт / Красота».
class OrdersFilter extends StatelessWidget {
  const OrdersFilter({super.key, required this.registry, required this.selected, required this.onSelected});
  final VerticalRegistry registry;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    Widget chip(Key key, String label, String? code) => Padding(
          padding: EdgeInsets.only(right: u(14)),
          child: ChoiceChip(
            key: key,
            label: Text(label, style: zHomeText(size: u(27), weight: FontWeight.w700, color: selected == code ? c.accent : c.ink)),
            selected: selected == code,
            showCheckmark: false,
            selectedColor: c.accentSoft,
            backgroundColor: c.card,
            side: BorderSide(color: selected == code ? c.accent : c.cardBorder),
            onSelected: (_) => onSelected(code),
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.fromLTRB(u(40), 0, u(40), u(16)),
      child: Row(children: [
        chip(const Key('orders-filter-all'), s['ordersAll'], null),
        chip(const Key('orders-filter-home_services'), s['ordersHome'], Vertical.homeServices),
        for (final m in registry.modules) chip(Key('orders-filter-${m.code}'), m.label(s), m.code),
      ]),
    );
  }
}
