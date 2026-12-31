import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'closed_order_row.dart';
import 'closed_order_timeline.dart';
import 'estimates_section.dart';
import 'order_cancellation_card.dart';
import 'order_rows.dart';
import 'price_format.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Cancelled and declined orders: they did no work, so they get their own presentation.
bool isClosedWithoutWork(Order order) => order.status == OrderStatus.cancelled || order.status == OrderStatus.declined;

/// BZ-V3-058: closing facts, contact, chronology, then the rows that open the rest of the order.
class ClosedOrderBody extends StatefulWidget {
  const ClosedOrderBody({super.key, required this.order, required this.api, required this.contact, required this.details});

  /// The customer and address rows between the reason and the chronology.
  final List<Widget> contact;
  final Order order;
  final OrdersApi api;

  /// Executor, map and work blocks shown under «Order details».
  final List<Widget> details;

  @override
  State<ClosedOrderBody> createState() => _ClosedOrderBodyState();
}

class _ClosedOrderBodyState extends State<ClosedOrderBody> with LiveReload<ClosedOrderBody> {
  List<OrderEvent>? _events;
  bool _failed = false;
  int? _estimateAmount;
  final _open = <String>{};

  @override
  String get liveBookingId => widget.order.id;

  @override
  Future<void> liveReload() async {
    final events = await widget.api.events(widget.order.id);
    if (mounted) setState(() { _events = events; _failed = false; });
    await _loadEstimates();
  }

  @override
  void initState() {
    super.initState();
    _loadEvents();
    _loadEstimates();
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

  Future<void> _loadEstimates() async {
    try {
      final all = await widget.api.estimates(widget.order.id);
      if (!mounted || all.isEmpty) return;
      final approved = all.where((e) => e.status == EstimateStatus.approved);
      setState(() => _estimateAmount = approved.isEmpty ? all.last.amountTenge : approved.fold<int>(0, (a, e) => a + e.amountTenge));
    } catch (_) {
      // no estimate row without data
    }
  }

  List<Widget> _section(String id, IconData icon, String label, List<Widget> Function() content) {
    final open = _open.contains(id);
    return [
      const SizedBox(height: ZSpace.sm),
      ClosedOrderRow(
        key: Key('closed-row-$id'),
        icon: icon,
        label: label,
        open: open,
        onTap: () => setState(() => open ? _open.remove(id) : _open.add(id)),
      ),
      if (open) ...[const SizedBox(height: ZSpace.sm), ...content()],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final order = widget.order;
    final note = order.note?.trim() ?? '';
    final amount = _estimateAmount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrderCancellationCard(order: order, events: _events ?? const [], loading: _events == null && !_failed),
        const SizedBox(height: 8),
        ...widget.contact,
        ClosedOrderTimeline(order: order, events: _events, failed: _failed, onRetry: _loadEvents),
        ..._section('details', Icons.description_outlined, s['closedDetailsRow'], () => widget.details),
        if (amount != null)
          ..._section('estimate', Icons.description_outlined, s['historyEstimateRow'].replaceAll('{amount}', formatPrice(amount)), () => [
            EstimatesSection(orderId: order.id, api: widget.api, order: order),
          ]),
        if (note.isNotEmpty)
          ..._section('comments', Icons.chat_bubble_outline, s['closedCommentsRow'], () => [OrderNote(note)]),
      ],
    );
  }
}
