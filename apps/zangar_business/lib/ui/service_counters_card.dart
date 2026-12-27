import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'strings.dart';

/// Server order counters of one own service inside the edit form. A load failure shows a
/// retry and never blocks saving the form.
class ServiceCountersCard extends StatefulWidget {
  const ServiceCountersCard({super.key, required this.api, required this.serviceId});
  final ServicesApi api;
  final String serviceId;

  @override
  State<ServiceCountersCard> createState() => _ServiceCountersCardState();
}

class _ServiceCountersCardState extends State<ServiceCountersCard> {
  ServiceStats? _stats;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final stats = await widget.api.serviceStats(widget.serviceId);
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    if (_failed) {
      return ZCard(
        key: const Key('service-stats'),
        child: Row(
          children: [
            Expanded(
              child: Text(
                s['serviceStatsFailed'],
                key: const Key('service-stats-failed'),
                style: theme.textTheme.bodyMedium?.copyWith(color: ZangarColors.of(context).danger),
              ),
            ),
            TextButton(key: const Key('service-stats-retry'), onPressed: _load, child: Text(s['retry'])),
          ],
        ),
      );
    }
    final stats = _stats;
    if (stats == null) return const ZSkeleton(key: Key('service-stats-loading'), height: 120);
    Widget metric(String label, int value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: ZSpace.sm),
          Text('$value', style: theme.textTheme.titleMedium),
        ],
      ),
    );
    return ZCard(
      key: const Key('service-stats'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['serviceStatsTitle'], style: theme.textTheme.titleMedium),
          const SizedBox(height: ZSpace.sm),
          metric(s['svcStatsTotal'], stats.ordersTotal),
          metric(s['activeOrders'], stats.activeOrders),
          metric(s['completedOrders'], stats.completedOrders),
          metric(s['orderTabCancelled'], stats.cancelledOrders),
          metric(s['sDeclined'], stats.declinedOrders),
        ],
      ),
    );
  }
}
