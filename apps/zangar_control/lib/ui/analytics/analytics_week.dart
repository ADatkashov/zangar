import 'package:material_ui/material_ui.dart';

import '../../orders/orders_api.dart';
import '../strings.dart';
import '../v2_list.dart';
import 'analytics_charts.dart';

/// "Popular services": the services with the most orders in the loaded sample.
class AnalyticsPopularServices extends StatelessWidget {
  const AnalyticsPopularServices({super.key, required this.orders});
  final List<ControlOrder> orders;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final byService = <String, int>{};
    for (final o in orders) {
      byService[o.serviceTitle] = (byService[o.serviceTitle] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in anaTop(byService, 4))
          V2Row(
            leading: const IconTile(icon: Icons.handyman_outlined),
            title: e.key,
            subtitle: '${e.value} ${s['cliOrdersUnit']}',
          ),
      ],
    );
  }
}
