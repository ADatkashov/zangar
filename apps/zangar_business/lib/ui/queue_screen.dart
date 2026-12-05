import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_screen.dart';
import 'strings.dart';

ZStatusKind kindOf(OrderStatus s) => switch (s) {
      OrderStatus.pending => ZStatusKind.pending,
      OrderStatus.confirmed || OrderStatus.assigned || OrderStatus.accepted || OrderStatus.enRoute || OrderStatus.arrived => ZStatusKind.confirmed,
      OrderStatus.inProgress => ZStatusKind.pending,
      OrderStatus.completed => ZStatusKind.success,
      OrderStatus.declined => ZStatusKind.declined,
      OrderStatus.cancelled => ZStatusKind.danger,
    };

String statusLabel(Strings s, OrderStatus st) => switch (st) {
      OrderStatus.pending => s['sPending'],
      OrderStatus.confirmed => s['sConfirmed'],
      OrderStatus.declined => s['sDeclined'],
      OrderStatus.cancelled => s['sCancelled'],
      OrderStatus.assigned => s['sAssigned'],
      OrderStatus.accepted => s['sAccepted'],
      OrderStatus.enRoute => s['sEnRoute'],
      OrderStatus.arrived => s['sArrived'],
      OrderStatus.inProgress => s['sInProgress'],
      OrderStatus.completed => s['sCompleted'],
    };

/// The company's request queue, read from the server (tenant resolved server-side). Open orders first, ordered by time.
class QueueScreen extends StatefulWidget {
  const QueueScreen({super.key, required this.api});
  final OrdersApi api;

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> {
  List<Order>? _orders;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await widget.api.list();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _open(Order o) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderScreen(order: o, api: widget.api)));
    if (mounted) _load(); // the list always reflects the server
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s['queue']),
        actions: [IconButton(key: const Key('refresh'), tooltip: s['refresh'], onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh))],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_loading && _orders == null) {
      return ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 96)),
      ]);
    }
    final e = _error;
    if (e != null && _orders == null) {
      if (e is OrdersApiException && e.notPartner) {
        return ZStateView(key: const Key('not-linked'), icon: Icons.link_off, title: s['notLinkedTitle'], message: s['notLinkedBody']);
      }
      return ZErrorState(key: const Key('queue-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final orders = [..._orders!]..sort((a, b) {
        final ac = a.isOpen ? 0 : 1, bc = b.isOpen ? 0 : 1;
        return ac != bc ? ac - bc : a.slot.compareTo(b.slot);
      });
    if (orders.isEmpty) {
      return ZEmptyState(key: const Key('queue-empty'), title: s['jobsEmptyTitle'], message: s['jobsEmptyBody'], actionLabel: s['refresh'], onAction: _load);
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(ZSpace.md),
        itemCount: orders.length,
        separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
        itemBuilder: (context, i) {
          final o = orders[i];
          return ZCard(
            key: Key('order-${o.id}'),
            onTap: () => _open(o),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.serviceTitle, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: ZSpace.xs),
              Text(formatWhen(s.lang, o.slot), style: TextStyle(color: ZangarColors.of(context).muted)),
              Text(o.address, style: TextStyle(color: ZangarColors.of(context).muted)),
              if (o.specialistName != null) Text('${s['specialist']}: ${o.specialistName}', style: TextStyle(color: ZangarColors.of(context).muted)),
              const SizedBox(height: ZSpace.sm),
              ZStatusBadge(kind: kindOf(o.status), label: statusLabel(s, o.status)),
            ]),
          );
        },
      ),
    );
  }
}
