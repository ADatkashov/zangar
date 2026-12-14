import 'biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'decline_sheet.dart';
import 'order_screen.dart';
import 'queue_screen.dart' show DecisionDeadlineLabel, priceText;
import 'strings.dart';

/// Ref 17 — the incoming-order decision screen: what the customer asked, how long is left to
/// decide (server deadline, B1), and Accept / Decline. Accepting returns to the queue; the
/// assignment happens from the order detail as before.
class IncomingOrderScreen extends StatefulWidget {
  const IncomingOrderScreen({super.key, required this.api, required this.order});
  final OrdersApi api;
  final Order order;

  @override
  State<IncomingOrderScreen> createState() => _IncomingOrderScreenState();
}

class _IncomingOrderScreenState extends State<IncomingOrderScreen> {
  late Order _order = widget.order;
  bool _busy = false;
  String? _error;

  Future<void> _accept() async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await widget.api.act(_order.id, OrderAction.confirm);
      if (!mounted) return;
      setState(() {
        _order = updated;
        _busy = false;
      });
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s['actionFailed'];
        });
      }
    }
  }

  Future<void> _decline() async {
    if (_busy) return;
    final choice = await showDeclineSheet(context);
    if (choice == null || !mounted) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.act(_order.id, OrderAction.decline, declineReason: choice.reason, declineComment: choice.comment);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s['actionFailed'];
        });
      }
    }
  }

  Future<void> _call() async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await widget.api.requestCall(_order.id);
      if (!mounted) return;
      setState(() => _busy = false);
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          key: const Key('incoming-call-dialog'),
          title: Text(session.customerName ?? s['customer']),
          content: Text('${s['callCustomer']}: ${session.mode} — ${s['callMockNote']}'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close'])),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s['actionFailed'];
        });
      }
    }
  }

  Future<void> _openDetails() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => OrderScreen(order: _order, api: widget.api)),
    );
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: BizAppBar(title: Text(s['newOrderTitle'])),
      body: ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        // Ref-17 header: bolt medallion, decision-needed wording, countdown chip.
        ZCard(
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            CircleAvatar(
              backgroundColor: colors.error,
              child: const Icon(Icons.bolt, color: Colors.white),
            ),
            const SizedBox(width: ZSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s['newOrderTitle'], style: t.titleMedium?.copyWith(color: colors.error, fontWeight: FontWeight.w700)),
                Text(s['needsDecision'], style: t.bodyMedium?.copyWith(color: z.muted)),
              ]),
            ),
            if (_order.decisionDeadline != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.xs),
                decoration: BoxDecoration(color: colors.errorContainer, borderRadius: BorderRadius.circular(ZSpace.radius)),
                child: DecisionDeadlineLabel(key: const Key('incoming-deadline'), deadline: _order.decisionDeadline!),
              ),
          ]),
        ),
        const SizedBox(height: ZSpace.md),
        ZCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    _order.orderNumber.isEmpty ? _order.serviceTitle : '№ ${_order.orderNumber}',
                    key: const Key('incoming-order-number'),
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(_order.serviceTitle, style: t.bodyMedium?.copyWith(color: z.muted)),
                ]),
              ),
              if (priceText(s, _order) != null)
                Text(priceText(s, _order)!, key: const Key('incoming-price'), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: ZSpace.md),
            _Fact(
              icon: Icons.location_on_outlined,
              label: s['address'],
              value: _order.address,
              trailing: IconButton(
                key: const Key('incoming-open-map'),
                tooltip: s['orderDetails'],
                onPressed: _openDetails,
                icon: const Icon(Icons.map_outlined),
              ),
            ),
            _Fact(icon: Icons.calendar_month_outlined, label: s['when'], value: formatWhen(s.lang, _order.slot)),
            if (_order.customerName != null)
              _Fact(
                icon: Icons.person_outline,
                label: s['customer'],
                value: _order.customerName!,
                trailing: IconButton(
                  key: const Key('incoming-call'),
                  tooltip: s['callCustomer'],
                  onPressed: _busy ? null : _call,
                  icon: const Icon(Icons.call_outlined),
                ),
              ),
            if (_order.note != null && _order.note!.trim().isNotEmpty) ...[
              const SizedBox(height: ZSpace.sm),
              _Fact(icon: Icons.chat_bubble_outline, label: s['note'], value: ''),
              Container(
                key: const Key('incoming-note'),
                padding: const EdgeInsets.all(ZSpace.sm),
                decoration: BoxDecoration(color: colors.secondaryContainer, borderRadius: BorderRadius.circular(ZSpace.radius)),
                child: Text(_order.note!, style: t.bodyMedium),
              ),
            ],
          ]),
        ),
        const SizedBox(height: ZSpace.md),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              key: const Key('incoming-decline'),
              onPressed: _busy ? null : _decline,
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
              child: Text(s['decline']),
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: FilledButton(
              key: const Key('incoming-accept'),
              onPressed: _busy ? null : _accept,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md)),
              child: Text(s['acceptOrder']),
            ),
          ),
        ]),
        if (_error != null) ...[
          const SizedBox(height: ZSpace.sm),
          Text(_error!, key: const Key('incoming-error'), style: t.bodyMedium?.copyWith(color: colors.error, fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: ZSpace.md),
        Container(
          padding: const EdgeInsets.all(ZSpace.sm),
          decoration: BoxDecoration(color: colors.secondaryContainer, borderRadius: BorderRadius.circular(ZSpace.radius)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, color: colors.onSecondaryContainer),
            const SizedBox(width: ZSpace.sm),
            Expanded(child: Text(s['incomingInfoNote'], style: t.bodyMedium)),
          ]),
        ),
      ]),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value, this.trailing});
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Icon(icon, color: z.primary),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: t.bodySmall?.copyWith(color: z.muted)),
            if (value.isNotEmpty) Text(value, style: t.bodyLarge),
          ]),
        ),
        ?trailing,
      ]),
    );
  }
}
