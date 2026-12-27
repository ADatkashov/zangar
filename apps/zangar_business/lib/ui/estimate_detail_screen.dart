import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../orders/work_report.dart';
import 'biz_chrome.dart';
import 'biz_colors.dart';
import 'estimate_edit_screen.dart';
import 'node_stepper.dart';
import 'order_brief_card.dart';
import 'order_presentation.dart' show actorLabel, eventActionLabel, priceText;
import 'price_format.dart' show formatPrice;
import 'strings.dart';
import '../realtime/live_reload.dart';

/// One estimate in full (ref 25): order card with the approval pill, grouped
/// work/material lines with totals, the approval stepper, a status note and
/// refresh/history actions. An open estimate can be revised («Изменить смету»)
/// by the company while the order is arrived or in progress; the customer
/// decides on the latest revision, so the button is hidden once it is decided.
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
      builder: (dialogContext) => AlertDialog(
        key: const Key('estimate-history-dialog'),
        title: Text(s['estimateHistory']),
        content: SizedBox(
          width: double.maxFinite,
          child: events.isEmpty
              ? Text(s['historyEmpty'], style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(color: ZangarColors.of(dialogContext).muted))
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final e in events)
                      ListTile(
                        dense: true,
                        title: Text('${eventActionLabel(s, e.action)} · ${actorLabel(s, e.actorRole)}'),
                        trailing: Text(formatDayTime(s, e.at)),
                      ),
                  ],
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
      ),
    );
  }

  Widget _orderCard(Strings s) {
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final order = _order;
    final (String pill, Color bg, Color fg, IconData? icon) = switch (_estimate.status) {
      EstimateStatus.proposed => (s['estimateAwaitingApproval'], dark ? BizColors.warningSurfaceDark : BizColors.warningSurface, BizColors.warningText, null),
      EstimateStatus.approved => (s['estimateAgreedShort'], BizColors.successSurface, BizColors.success, Icons.check_circle),
      EstimateStatus.rejected => (s['estimateRejected'], dark ? BizColors.dangerSurfaceDark : BizColors.dangerSurface, BizColors.danger, null),
      EstimateStatus.withdrawn => (s['estimateWithdrawn'], colors.skeleton, colors.muted, null),
    };
    return OrderBriefCard(
      key: const Key('estimate-order-card'),
      title: order.serviceTitle,
      titleKey: const Key('estimate-service-title'),
      price: priceText(s, order),
      priceKey: const Key('estimate-price'),
      status: OrderPill(pill, key: const Key('estimate-status-pill'), background: bg, foreground: fg, icon: icon),
    );
  }

  Widget _group(Strings s, String title, IconData icon, List<EstimateLine> lines) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final total = lines.fold<int>(0, (a, l) => a + l.lineTotalTenge);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
          decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              Icon(icon, color: BizColors.brand, size: 20),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
              Text(formatPrice(total), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    line.unit.isEmpty ? line.title : '${line.title} (${line.qty} ${line.unit})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted),
                  ),
                ),
                Text(formatPrice(line.lineTotalTenge), style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
      ],
    );
  }

  Widget _stepper(Strings s) {
    final done = _estimate.status == EstimateStatus.approved;
    String hhmm(DateTime? d) => d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return NodeStepper(
      labels: [s['estimateStepCreated'], s['estimateStepAwaiting'], s['estimateStepAgreed'], s['estimateStepExecution']],
      current: done ? 2 : 1,
      // An approved estimate has passed the approval node; execution is not an estimate state.
      allDone: false,
      times: [hhmm(_estimate.createdAt), '', done ? hhmm(_estimate.decidedAt) : ''],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final order = _order;
    final serviceLines = [for (final l in _estimate.lines) if (l.kind == 'service') l];
    final materialLines = [for (final l in _estimate.lines) if (l.kind == 'material') l];
    final hasLines = _estimate.lines.isNotEmpty;
    final note = switch (_estimate.status) {
      EstimateStatus.proposed => s['estimateSentNote'],
      EstimateStatus.approved => s['estimateApprovedNote'],
      EstimateStatus.rejected => s['estimateRejected'],
      EstimateStatus.withdrawn => s['estimateWithdrawn'],
    };
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['estimateDetailTitle']),
        subtitle: order.orderNumber.isEmpty ? null : '${s['orderWord']} №${order.orderNumber}',
      ),
      body: ListView(
        key: const Key('estimate-detail'),
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
        children: [
          _orderCard(s),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s['estimateDetailsCard'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.sm),
                if (hasLines) ...[
                  if (serviceLines.isNotEmpty) _group(s, s['estimateWorks'], Icons.handyman_outlined, serviceLines),
                  if (serviceLines.isNotEmpty && materialLines.isNotEmpty) const SizedBox(height: ZSpace.sm),
                  if (materialLines.isNotEmpty) _group(s, s['estimateMaterials'], Icons.layers_outlined, materialLines),
                ] else
                  Row(
                    children: [
                      Expanded(child: Text(_estimate.title, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted))),
                      Text(formatPrice(_estimate.amountTenge), style: theme.textTheme.bodyMedium),
                    ],
                  ),
                if ((_estimate.note ?? '').isNotEmpty) ...[
                  const SizedBox(height: ZSpace.sm),
                  Text(_estimate.note!, style: theme.textTheme.bodyMedium?.copyWith(color: colors.muted)),
                ],
                const SizedBox(height: ZSpace.md),
                Container(
                  key: const Key('estimate-detail-total'),
                  padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
                  decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface, borderRadius: BorderRadius.circular(12)),
                  child: Row(
                    children: [
                      Expanded(child: Text(s['estimateGrandTotal'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                      Text(formatPrice(_estimate.amountTenge), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s['estimateApprovalStatus'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.md),
                _stepper(s),
                const SizedBox(height: ZSpace.md),
                Container(
                  key: const Key('estimate-status-note'),
                  padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
                  decoration: BoxDecoration(color: dark ? BizColors.infoSurfaceDark : BizColors.infoSurface, borderRadius: BorderRadius.circular(16)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.info_outline, color: BizColors.info, size: 22),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(child: Text(note, style: theme.textTheme.bodyMedium)),
                  ]),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          FilledButton.icon(
            key: const Key('estimate-refresh-status'),
            onPressed: _busy ? null : _refresh,
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            icon: const Icon(Icons.check),
            label: Text(s['estimateRefreshStatus']),
          ),
          if (_canEdit && PartnerAccessScope.of(context).canWriteJob) ...[
            const SizedBox(height: ZSpace.sm),
            OutlinedButton.icon(
              key: const Key('estimate-edit'),
              onPressed: _busy ? null : _edit,
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              icon: const Icon(Icons.edit_outlined),
              label: Text(s['estimateEdit']),
            ),
          ],
          const SizedBox(height: ZSpace.md),
          Material(
            color: colors.card,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: colors.outline.withValues(alpha: 0.6))),
            child: InkWell(
              key: const Key('estimate-history-row'),
              borderRadius: BorderRadius.circular(16),
              onTap: _busy ? null : () => _history(s),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 14),
                child: Row(
                  children: [
                    const Icon(Icons.schedule_outlined, color: BizColors.brand, size: 22),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(child: Text(s['estimateHistory'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                    Icon(Icons.chevron_right, color: colors.muted),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
