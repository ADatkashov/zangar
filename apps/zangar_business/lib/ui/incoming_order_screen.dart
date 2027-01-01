import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'accept_flow.dart';
import 'accept_sheet.dart';
import 'decline_screen.dart';
import 'order_screen.dart';
import 'order_presentation.dart' show orderAddress, priceText, DeadlineTicker;
import 'order_dialogs.dart';
import 'order_problem_photos.dart';
import 'strings.dart';
import 'v31_work_theme.dart';
import '../realtime/live_reload.dart';

/// V3.1 «Новый заказ» (BZ-V3-032) — the incoming-order decision screen: what the customer asked, how long is left to
/// decide (server deadline, B1), and Accept / Decline. Accepting returns to the queue; the
/// assignment happens from the order detail as before.
class IncomingOrderScreen extends StatefulWidget {
  const IncomingOrderScreen({super.key, required this.api, required this.order});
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

  /// BZ-V3-040 «from the order»: the sheet takes the request and picks the master, then the queue shows the result.
  Future<void> _accept() async {
    if (_busy) return;
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final flow = await showAcceptSheet(context, widget.api, _order);
    if (!mounted) return;
    final accepted = flow.accepted;
    final stale = flow.stale;
    if (accepted == null) {
      setState(() {
        _busy = false;
        if (stale != null) _error = s[_failureKey(stale)];
        _gone = stale != null || flow.stage == AcceptStage.expired;
      });
      return;
    }
    final api = widget.api;
    navigator.pop(true);
    announceAccepted(
      messenger,
      s,
      accepted,
      actionLabel: accepted.specialistId == null ? s['assign'] : s['openOrder'],
      onAction: () => navigator.push(MaterialPageRoute<void>(builder: (_) => OrderScreen(order: accepted, api: api))),
    );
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
      await showCallSession(context, session, key: const Key('incoming-call-dialog'));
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
    // Only reading the order keeps the decision here; once it was decided there, leave for the queue.
    Order? fresh;
    try {
      fresh = (await widget.api.list()).where((o) => o.id == _order.id).firstOrNull;
    } catch (_) {
      fresh = null;
    }
    if (!mounted) return;
    if (fresh == null || !fresh.canDecide) return Navigator.pop(context, true);
    setState(() => _order = fresh!);
  }

  /// Null when there is neither a point nor an address: the row then offers nothing.
  VoidCallback? _mapAction(Strings s) {
    final point = MapDestination.tryParse(_order.latitude, _order.longitude);
    final address = _order.street.trim().isEmpty ? null : orderAddress(s, _order);
    if (point == null && address == null) return null;
    return () => openInMaps(context, action: MapAction.show, destination: point, address: address);
  }

  Widget _countdown(Strings s) => DeadlineTicker(
    deadline: _order.decisionDeadline!,
    builder: (context) {
      final left = _order.decisionDeadline!.difference(CityTime.now());
      return ZStatusBadge(
        key: const Key('incoming-deadline'),
        kind: ZStatusKind.danger,
        label: left.inSeconds <= 0 ? s['decisionExpired'] : s['decisionLeft'].replaceAll('{n}', '${(left.inSeconds / 60).ceil()}'),
      );
    },
  );

  /// The V3.1 theme for this screen; the builder gives its children a context that sees it.
  @override
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _content));

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final colors = Theme.of(context).colorScheme;
    final access = PartnerAccessScope.of(context);
    final price = priceText(s, _order);
    final note = _order.note?.trim() ?? '';
    final canCall = access.canWriteJob;
    return Scaffold(
      appBar: AppBar(title: Text(s['incomingHeader']), centerTitle: true, backgroundColor: Theme.of(context).scaffoldBackgroundColor, scrolledUnderElevation: 0),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
        children: [
          if (_order.decisionDeadline != null || _order.urgent)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: Wrap(spacing: ZSpace.xs, runSpacing: ZSpace.xs, children: [
                if (_order.decisionDeadline != null) _countdown(s),
                if (_order.urgent) ZStatusBadge(kind: ZStatusKind.danger, label: s['urgentOrder']),
              ]),
            ),
          // The full order (history, earlier messages) stays one tap away behind the title.
          Semantics(
            button: true,
            hint: s['orderDetails'],
            child: InkWell(
            key: const Key('incoming-details'),
            onTap: _openDetails,
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (_order.orderNumber.isNotEmpty)
                    Text('№${_order.orderNumber}', key: const Key('incoming-order-number'), style: t.bodyMedium?.copyWith(color: z.muted)),
                  Text(_order.serviceTitle, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                ]),
              ),
              Icon(Icons.chevron_right, color: z.muted),
            ]),
          ),
          ),
          const SizedBox(height: ZSpace.xs),
          Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: ZSpace.sm, children: [
            Text(formatSlotRange(s, _order.slot, _order.slotMinutes), key: const Key('incoming-when'), style: t.bodyLarge?.copyWith(color: z.muted)),
            if (price != null) Text(price, key: const Key('incoming-price'), style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: ZSpace.sm),
          if (_order.customerName != null) ...[
            _Row(
              key: const Key('incoming-call'),
              icon: Icons.call_outlined,
              title: _order.customerName!,
              subtitle: canCall ? s['customerCallHint'] : s['customer'],
              onTap: canCall && !_busy ? _call : null,
            ),
            Divider(height: 1, color: z.outline),
          ],
          _Row(
            key: const Key('incoming-open-map'),
            icon: Icons.location_on_outlined,
            title: _order.street.trim().isEmpty ? s['address'] : orderAddress(s, _order),
            subtitle: s['openOnMapHint'],
            onTap: _mapAction(s),
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: ZSpace.sm),
            Container(
              key: const Key('incoming-note'),
              padding: const EdgeInsets.all(ZSpace.sm),
              decoration: BoxDecoration(color: colors.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s['customerComment'], style: t.bodySmall?.copyWith(color: z.muted, fontWeight: FontWeight.w700)),
                const SizedBox(height: ZSpace.xs),
                Text(note, style: t.bodyLarge),
              ]),
            ),
          ],
          OrderProblemPhotos(api: widget.api, order: _order, plain: true),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.sm),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) ...[
              Text(_error!, key: const Key('incoming-error'), textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: colors.error, fontWeight: FontWeight.w600)),
              const SizedBox(height: ZSpace.sm),
            ],
            if (access.canDecideOrders) ...[
              FilledButton(
                key: const Key('incoming-accept'),
                onPressed: _busy || _gone ? null : _accept,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: Text(s['incomingAccept']),
              ),
              TextButton(
                key: const Key('incoming-decline'),
                onPressed: _busy || _gone ? null : _decline,
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(ZSpace.minTarget)),
                child: Text(s['decline']),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.icon, required this.title, required this.subtitle, this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Semantics(
      button: onTap != null,
      child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 20),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
              Text(subtitle, style: t.bodySmall?.copyWith(color: z.muted)),
            ]),
          ),
          if (onTap != null) Icon(Icons.chevron_right, color: z.muted),
        ]),
      ),
      ),
    );
  }
}
