import 'biz_chrome.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_colors.dart';
import 'decline_screen.dart';
import 'order_screen.dart';
import 'order_presentation.dart' show orderAddress, priceText, DeadlineTicker;
import 'order_map_actions.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Ref 17 — the incoming-order decision screen: what the customer asked, how long is left to
/// decide (server deadline, B1), and Accept / Decline. Accepting returns to the queue; the
/// assignment happens from the order detail as before.
class IncomingOrderScreen extends StatefulWidget {
  const IncomingOrderScreen({super.key, required this.api, required this.order, required this.notificationsBuilder});
  final WidgetBuilder notificationsBuilder;
  final OrdersApi api;
  final Order order;

  @override
  State<IncomingOrderScreen> createState() => _IncomingOrderScreenState();
}

class _IncomingOrderScreenState extends State<IncomingOrderScreen> with LiveReload<IncomingOrderScreen> {
  late Order _order = widget.order;
  bool _busy = false;
  String? _error;

  /// Set once the order no longer waits for this company's decision (taken, cancelled, expired).
  bool _gone = false;

  @override
  String get liveBookingId => _order.id;

  @override
  bool get liveBusy => _busy;

  @override
  Future<void> liveReload() async {
    final fresh = (await widget.api.list()).where((o) => o.id == _order.id).firstOrNull;
    if (!mounted) return;
    if (_busy) return liveMissed();
    setState(() {
      _gone = fresh == null || !fresh.canDecide;
      if (fresh != null) _order = fresh;
      _error = _gone ? Strings.of(context)['actionStale'] : null;
    });
  }

  /// Says why a decision was refused: the slot was taken, or the request has already moved on.
  String _failureKey(Object error) {
    if (error is! OrdersApiException) return 'actionFailed';
    if (error.slotConflict) return 'slotConflict';
    return error.invalidState || error.notFound ? 'actionStale' : 'actionFailed';
  }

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
      ZHaptics.success();
      setState(() {
        _order = updated;
        _busy = false;
      });
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s[_failureKey(e)];
        });
      }
    }
  }

  Future<void> _decline() async {
    if (_busy) return;
    final choice = await showDeclineScreen(context, _order);
    if (choice == null || !mounted) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.act(_order.id, OrderAction.decline, declineReason: choice.reason, declineComment: choice.comment);
      if (!mounted) return;
      ZHaptics.success();
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s[_failureKey(e)];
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

  /// Countdown chip content (ref 17): mm:ss to the server deadline (the server auto-declines past it).
  String _deadlineChipText(Strings s) {
    final deadline = _order.decisionDeadline!;
    final remaining = deadline.difference(CityTime.now());
    if (remaining.isNegative || remaining == Duration.zero) return s['decisionExpired'];
    final mm = remaining.inMinutes.toString().padLeft(2, '0');
    final ss = (remaining.inSeconds % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      // Ref 17: lockup with the notifications bell, no title (the card carries it).
      appBar: BizAppBar(
        actions: [
          IconButton(
            key: const Key('incoming-bell'),
            tooltip: s['notificationsTitle'],
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: widget.notificationsBuilder)),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(ZSpace.md), children: [
        // Ref 17: one white card — bolt header, number/price, facts, comment, actions.
        ZCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFF7A1A), Color(0xFFF44336)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
                child: const Icon(Icons.bolt, color: Colors.white, size: 28),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['newOrderTitle'], style: t.titleLarge?.copyWith(color: BizColors.urgent, fontWeight: FontWeight.w800)),
                  Text(s['needsDecision'], style: t.bodyMedium?.copyWith(color: z.muted)),
                ]),
              ),
              if (_order.decisionDeadline != null)
                DeadlineTicker(
                  deadline: _order.decisionDeadline!,
                  builder: (context) => Container(
                  key: const Key('incoming-deadline'),
                  padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.xs),
                  decoration: BoxDecoration(color: dark ? BizColors.dangerSurfaceDark : BizColors.dangerSurface, borderRadius: BorderRadius.circular(999)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.schedule_outlined, size: 16, color: BizColors.urgent),
                    const SizedBox(width: 4),
                    Semantics(
                      label: '${s['decisionRemaining']} ${_deadlineChipText(s)}',
                      child: ExcludeSemantics(
                        child: Text(_deadlineChipText(s), style: t.bodyMedium?.copyWith(color: BizColors.urgent, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ]),
                ),
                ),
            ]),
            const SizedBox(height: ZSpace.md),
            Divider(height: 1, color: z.outline.withValues(alpha: 0.6)),
            const SizedBox(height: ZSpace.md),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    _order.orderNumber.isEmpty ? _order.serviceTitle : '№${_order.orderNumber}',
                    key: const Key('incoming-order-number'),
                    style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(_order.serviceTitle, style: t.bodyLarge?.copyWith(color: z.muted)),
                ]),
              ),
              if (priceText(s, _order) != null)
                Text(priceText(s, _order)!, key: const Key('incoming-price'), style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: ZSpace.md),
            _Fact(
              icon: Icons.location_on_outlined,
              label: s['address'],
              value: orderAddress(s, _order),
              trailing: IconButton(
                key: const Key('incoming-open-map'),
                tooltip: s['orderDetails'],
                onPressed: _openDetails,
                icon: const Icon(Icons.map_outlined, color: BizColors.brand),
                style: IconButton.styleFrom(backgroundColor: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999))),
              ),
            ),
            OrderMapActions(order: _order, padding: const EdgeInsets.only(bottom: ZSpace.sm)),
            _Fact(icon: Icons.calendar_month_outlined, label: s['desiredTime'], value: formatSlotRange(s, _order.slot, _order.slotMinutes), valueKey: const Key('incoming-when')),
            if (_order.customerName != null)
              _Fact(
                icon: Icons.person_outline,
                label: s['customer'],
                value: _order.customerName!,
                trailing: !PartnerAccessScope.of(context).canWriteJob ? null : IconButton(
                  key: const Key('incoming-call'),
                  tooltip: s['callCustomer'],
                  onPressed: _busy ? null : _call,
                  icon: const Icon(Icons.call_outlined, color: BizColors.brand),
                  style: IconButton.styleFrom(backgroundColor: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999))),
                ),
              ),
            if (_order.note != null && _order.note!.trim().isNotEmpty) ...[
              const SizedBox(height: ZSpace.sm),
              Row(children: [
                const Icon(Icons.chat_bubble_outline, color: BizColors.brand, size: 20),
                const SizedBox(width: ZSpace.xs),
                Text(s['customerComment'], style: t.bodyMedium?.copyWith(color: z.muted)),
              ]),
              const SizedBox(height: ZSpace.xs),
              Container(
                key: const Key('incoming-note'),
                padding: const EdgeInsets.all(ZSpace.sm),
                decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : const Color(0xFFEAECFB), borderRadius: BorderRadius.circular(12)),
                child: Text(_order.note!, style: t.bodyMedium),
              ),
            ],
            const SizedBox(height: ZSpace.md),
            if (PartnerAccessScope.of(context).canDecideOrders) Row(children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('incoming-decline'),
                  onPressed: _busy || _gone ? null : _decline,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
                    foregroundColor: BizColors.brand,
                    side: const BorderSide(color: BizColors.brand),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(s['decline']),
                ),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: FilledButton(
                  key: const Key('incoming-accept'),
                  onPressed: _busy || _gone ? null : _accept,
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  child: Text(s['acceptOrder']),
                ),
              ),
            ]),
            if (_error != null) ...[
              const SizedBox(height: ZSpace.sm),
              Text(_error!, key: const Key('incoming-error'), style: t.bodyMedium?.copyWith(color: colors.error, fontWeight: FontWeight.w600)),
            ],
          ]),
        ),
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
  const _Fact({required this.icon, required this.label, required this.value, this.trailing, this.valueKey});
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface, borderRadius: BorderRadius.circular(999)),
          child: Icon(icon, color: BizColors.brand),
        ),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: t.bodySmall?.copyWith(color: z.muted)),
            if (value.isNotEmpty) Text(value, key: valueKey, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600)),
          ]),
        ),
        ?trailing,
      ]),
    );
  }
}
