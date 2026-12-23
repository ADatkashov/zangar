import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../orders/work_report.dart';
import 'biz_chrome.dart';
import 'estimate_edit_screen.dart';
import 'order_presentation.dart' show actorLabel, eventActionLabel, orderAddress, priceText;
import 'price_format.dart' show formatPrice;
import 'strings.dart';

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

class _EstimateDetailScreenState extends State<EstimateDetailScreen> {
  late OrderEstimate _estimate = widget.estimate;
  bool _busy = false;

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final fresh = await widget.api.estimates(widget.order.id);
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
      (widget.order.status == OrderStatus.arrived || widget.order.status == OrderStatus.inProgress);

  Future<void> _edit() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => EstimateEditScreen(api: _work!, order: widget.order, estimate: _estimate)),
    );
    if (saved == true && mounted) await _refresh();
  }

  Future<void> _history(Strings s) async {
    List<OrderEvent> events = const [];
    try {
      events = [for (final e in await widget.api.events(widget.order.id)) if (e.action.contains('estimate')) e];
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
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final order = widget.order;
    final price = priceText(s, order);
    final (String pill, Color bg, Color fg, IconData? pillIcon) = switch (_estimate.status) {
      EstimateStatus.proposed => (s['estimateAwaitingApproval'], dark ? const Color(0xFF3A2A1A) : const Color(0xFFFDEBD7), const Color(0xFFB45309), null),
      EstimateStatus.approved => (s['estimateAgreedShort'], const Color(0xFFD9FBE7), const Color(0xFF067647), Icons.check_circle),
      EstimateStatus.rejected => (s['estimateRejected'], dark ? const Color(0xFF3A2430) : const Color(0xFFFDECEC), const Color(0xFFE5484D), null),
      EstimateStatus.withdrawn => (s['estimateWithdrawn'], colors.skeleton, colors.muted, null),
    };
    return ZCard(
      key: const Key('estimate-order-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
                child: const Icon(Icons.plumbing_outlined, color: Color(0xFF7025EF), size: 30),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Text(order.serviceTitle, key: const Key('estimate-service-title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: ZSpace.sm),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (price != null)
                      Text(price, key: const Key('estimate-price'), maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: ZSpace.xs),
                    Container(
                      key: const Key('estimate-status-pill'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (pillIcon != null) ...[Icon(pillIcon, size: 14, color: fg), const SizedBox(width: 4)],
                        Flexible(child: Text(pill, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: fg, fontWeight: FontWeight.w700))),
                      ]),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
          const SizedBox(height: ZSpace.sm),
          Row(children: [
            const Icon(Icons.calendar_month_outlined, color: Color(0xFF7025EF), size: 22),
            const SizedBox(width: ZSpace.sm),
            Expanded(child: Text(formatSlotRange(s, order.slot, order.slotMinutes), style: theme.textTheme.bodyMedium)),
          ]),
          const SizedBox(height: ZSpace.xs),
          Row(children: [
            const Icon(Icons.location_on_outlined, color: Color(0xFF7025EF), size: 22),
            const SizedBox(width: ZSpace.sm),
            Expanded(child: Text(orderAddress(Strings.of(context), order), style: theme.textTheme.bodyMedium)),
          ]),
        ],
      ),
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
          decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF7025EF), size: 20),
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
    final theme = Theme.of(context);
    final labels = [s['estimateStepCreated'], s['estimateStepAwaiting'], s['estimateStepAgreed'], s['estimateStepExecution']];
    final current = switch (_estimate.status) {
      EstimateStatus.proposed => 1,
      EstimateStatus.approved => 2,
      EstimateStatus.rejected || EstimateStatus.withdrawn => 1,
    };
    final done = _estimate.status == EstimateStatus.approved;
    String hhmm(DateTime? d) => d == null ? '' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final times = [
      hhmm(_estimate.createdAt),
      '',
      done ? hhmm(_estimate.decidedAt) : '',
      '',
    ];
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < 4; i++)
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (done || i < current || i == current) ? const Color(0xFF7025EF) : ZangarColors.of(context).card,
                    border: Border.all(color: (done || i < current || i == current) ? Colors.white.withValues(alpha: 0.9) : ZangarColors.of(context).outline, width: 2),
                  ),
                  child: Icon(
                    done || i < current ? Icons.check : i == current ? Icons.play_arrow : null,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: ZSpace.xs),
                Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: i <= current || done ? const Color(0xFF7025EF) : ZangarColors.of(context).muted,
                    fontWeight: i == current || done ? FontWeight.w700 : null,
                  ),
                ),
                if (times[i].isNotEmpty) Text(times[i], style: theme.textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
              ],
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) => Stack(
        children: [
          Positioned(
            top: 14,
            left: c.maxWidth / 8,
            right: c.maxWidth / 8,
            child: Container(height: 2, color: const Color(0xFF7025EF).withValues(alpha: 0.4)),
          ),
          row,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final order = widget.order;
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
                  decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(12)),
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
                  decoration: BoxDecoration(color: dark ? const Color(0xFF1E2A3D) : const Color(0xFFEDF2F9), borderRadius: BorderRadius.circular(16)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.info_outline, color: Color(0xFF2F6FED), size: 22),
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
                    const Icon(Icons.schedule_outlined, color: Color(0xFF7025EF), size: 22),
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
