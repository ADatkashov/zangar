import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../orders/work_report.dart';
import 'estimate_edit_screen.dart';
import 'order_presentation.dart' show actorLabel, eventActionLabel;
import 'order_v31.dart';
import 'price_format.dart' show formatPrice;
import 'strings.dart';
import 'v31_work_theme.dart';
import '../realtime/live_reload.dart';

/// One estimate in full (BZ-V3-053). An open estimate can be revised («Изменить смету») by the company while the
/// order is arrived or in progress; the customer decides on the latest revision, so the button is hidden once it
/// is decided.
class EstimateDetailScreen extends StatefulWidget {
  const EstimateDetailScreen({super.key, required this.api, required this.order, required this.estimate});
  final OrdersApi api;
  final Order order;
  final OrderEstimate estimate;

  @override
  State<EstimateDetailScreen> createState() => _EstimateDetailScreenState();
}

class _EstimateDetailScreenState extends State<EstimateDetailScreen> with LiveReload<EstimateDetailScreen> {
  late OrderEstimate _estimate = widget.estimate;
  late Order _order = widget.order;
  bool _busy = false;

  @override
  String get liveBookingId => _order.id;

  @override
  Future<void> liveReload() async {
    final estimate = (await widget.api.estimates(_order.id)).where((e) => e.id == _estimate.id).firstOrNull;
    final order = (await widget.api.list()).where((o) => o.id == _order.id).firstOrNull;
    if (mounted) setState(() { _estimate = estimate ?? _estimate; _order = order ?? _order; });
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final fresh = await widget.api.estimates(_order.id);
      for (final e in fresh) {
        if (e.id == _estimate.id && mounted) setState(() => _estimate = e);
      }
    } catch (_) {
      // keep the last known estimate; the next visit re-reads it
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  WorkReportApi? get _work => WorkReportApi.forOrders(widget.api);

  bool get _canEdit =>
      _work != null &&
      _estimate.status == EstimateStatus.proposed &&
      (_order.status == OrderStatus.arrived || _order.status == OrderStatus.inProgress);

  Future<void> _edit() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => EstimateEditScreen(api: _work!, order: _order, estimate: _estimate)),
    );
    if (saved == true && mounted) await _refresh();
  }

  Future<void> _history(Strings s) async {
    List<OrderEvent> events = const [];
    try {
      events = [for (final e in await widget.api.events(_order.id)) if (e.action.contains('estimate')) e];
    } catch (_) {
      events = const [];
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => V31WorkTheme(
        child: Builder(
          builder: (dialog) => OrderDialog(
            key: const Key('estimate-history-dialog'),
            title: s['estimateHistory'],
            body: events.isEmpty
                ? s['historyEmpty']
                : [for (final e in events) '${eventActionLabel(s, e.action)} · ${actorLabel(s, e.actorRole)} · ${formatDayTime(s, e.at)}'].join('\n'),
            actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: Text(s['close']))],
          ),
        ),
      ),
    );
  }

  ZStatusBadge _badge(Strings s) {
    final (ZStatusKind kind, String label) = switch (_estimate.status) {
      EstimateStatus.proposed => (ZStatusKind.pending, s['estimateAwaitingApproval']),
      EstimateStatus.approved => (ZStatusKind.success, s['estimateAgreedShort']),
      EstimateStatus.rejected => (ZStatusKind.danger, s['estimateRejected']),
      EstimateStatus.withdrawn => (ZStatusKind.neutral, s['estimateWithdrawn']),
    };
    return ZStatusBadge(key: const Key('estimate-status-pill'), kind: kind, label: label);
  }

  Widget _line(ZV31 z, String title, int amount) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Text(title, style: ZV31Text.body.copyWith(color: z.inkMuted))),
      const SizedBox(width: 12),
      Text(formatPrice(amount), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
    ]),
  );

  /// BZ-V3-053: the lines the server holds, their total and, while the customer has not decided, the revision.
  @override
  Widget build(BuildContext context) {
    final canEdit = _canEdit && PartnerAccessScope.of(context).canWriteJob;
    return OrderFlowScaffold(
      footer: [
        if (canEdit)
          Builder(
            builder: (context) => OutlinedButton(
              key: const Key('estimate-edit'),
              onPressed: _busy ? null : _edit,
              child: Text(Strings.of(context)['estimateEdit']),
            ),
          ),
        Builder(
          builder: (context) => TextButton(
            key: const Key('estimate-refresh-status'),
            onPressed: _busy ? null : _refresh,
            child: Text(Strings.of(context)['estimateRefreshStatus']),
          ),
        ),
      ],
      body: Builder(builder: _body),
    );
  }

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final number = _order.orderNumber;
    final lines = _estimate.lines;
    final note = switch (_estimate.status) {
      EstimateStatus.proposed => s['estimateSentNote'],
      EstimateStatus.approved => s['estimateApprovedNote'],
      EstimateStatus.rejected => s['estimateRejected'],
      EstimateStatus.withdrawn => s['estimateWithdrawn'],
    };
    return ListView(
      key: const Key('estimate-detail'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: _badge(s)),
        const SizedBox(height: 8),
        Semantics(
          header: true,
          child: Text(number.isEmpty ? s['estimateDetailTitle'] : '${s['estimateDetailTitle']} №$number', style: ZV31Text.title.copyWith(color: z.ink)),
        ),
        for (final (kind, title) in [('service', s['estimateWorks']), ('material', s['estimateMaterials'])])
          if (lines.any((l) => l.kind == kind)) ...[
            OrderHeading(title),
            for (final l in lines.where((l) => l.kind == kind)) _line(z, '${l.title} × ${l.qty}', l.lineTotalTenge),
          ],
        if (lines.isEmpty) ...[OrderHeading(s['estimateWorks']), _line(z, _estimate.title, _estimate.amountTenge)],
        Divider(color: z.divider),
        Padding(
          key: const Key('estimate-detail-total'),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Expanded(child: Text(s['estimateGrandTotal'], style: ZV31Text.subtitle.copyWith(color: z.ink))),
            Text(formatPrice(_estimate.amountTenge), style: ZV31Text.title.copyWith(color: z.ink)),
          ]),
        ),
        if ((_estimate.note ?? '').isNotEmpty) ...[
          const SizedBox(height: 8),
          OrderTextBlock(label: s['estimateNoteLabel'], children: [Text(_estimate.note!, style: ZV31Text.body.copyWith(color: z.ink))]),
        ],
        const SizedBox(height: 8),
        ZV31ListRow(
          key: const Key('estimate-history-row'),
          title: s['estimateHistory'],
          leading: const OrderIconTile(Icons.schedule_outlined),
          onTap: _busy ? null : () => _history(s),
        ),
        const SizedBox(height: 8),
        Text(note, key: const Key('estimate-status-note'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    );
  }
}
