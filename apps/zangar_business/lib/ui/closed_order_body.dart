import 'package:material_ui/material_ui.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'closed_order_timeline.dart';
import 'order_cancellation_card.dart';
import '../realtime/live_reload.dart';

/// Cancelled and declined orders: they did no work, so they get their own presentation.
bool isClosedWithoutWork(Order order) => order.status == OrderStatus.cancelled || order.status == OrderStatus.declined;

/// BZ-V3-058: closing reason, contact and chronology.
class ClosedOrderBody extends StatefulWidget {
  const ClosedOrderBody({super.key, required this.order, required this.api, required this.contact});

  /// The customer and address rows between the reason and the chronology.
  final List<Widget> contact;
  final Order order;
  final OrdersApi api;

  @override
  State<ClosedOrderBody> createState() => _ClosedOrderBodyState();
}

class _ClosedOrderBodyState extends State<ClosedOrderBody> with LiveReload<ClosedOrderBody> {
  List<OrderEvent>? _events;
  bool _failed = false;

  @override
  String get liveBookingId => widget.order.id;

  @override
  Future<void> liveReload() async {
    final events = await widget.api.events(widget.order.id);
    if (mounted) setState(() { _events = events; _failed = false; });
  }

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    setState(() => _failed = false);
    try {
      final events = await widget.api.events(widget.order.id);
      if (mounted) setState(() => _events = events);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OrderCancellationCard(order: widget.order, events: _events ?? const [], loading: _events == null && !_failed),
      const SizedBox(height: 8),
      ...widget.contact,
      ClosedOrderTimeline(order: widget.order, events: _events, failed: _failed, onRetry: _loadEvents),
    ],
  );
}
