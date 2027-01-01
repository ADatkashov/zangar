import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../access/partner_access.dart';
import '../orders/orders_api.dart';
import '../orders/work_report.dart';
import 'estimate_detail_screen.dart';
import 'estimate_edit_screen.dart';
import 'order_v31.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';
import 'price_format.dart';

/// The prices proposed on site and what the customer decided. While the order is on site and nothing waits for the
/// customer, a role that may edit the job can propose one.
class EstimatesSection extends StatefulWidget {
  const EstimatesSection({super.key, required this.orderId, required this.api, this.order, this.showHeading = true, this.onChanged});

  /// Reloads the order after the proposal form: the server may have refused because its state moved.
  final Future<void> Function()? onChanged;

  /// False where the screen already has its own heading over the estimate.
  final bool showHeading;
  final String orderId;
  final OrdersApi api;

  /// When present, a card tap opens the full estimate screen (ref 25).
  final Order? order;

  @override
  State<EstimatesSection> createState() => _EstimatesSectionState();
}

class _EstimatesSectionState extends State<EstimatesSection> with LiveReload<EstimatesSection> {
  List<OrderEstimate>? _items;
  bool _failed = false;

  @override
  String get liveBookingId => widget.orderId;

  @override
  Future<void> liveReload() async {
    final items = await widget.api.estimates(widget.orderId);
    if (mounted) setState(() { _items = items; _failed = false; });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final d = await widget.api.estimates(widget.orderId);
      if (mounted) setState(() => _items = d);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _open(OrderEstimate e) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => EstimateDetailScreen(api: widget.api, order: widget.order!, estimate: e)),
    );
    if (mounted) await _load();
  }

  Future<void> _propose(WorkReportApi api, {required bool extra}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(builder: (_) => EstimateEditScreen.propose(api: api, order: widget.order!, extra: extra)),
    );
    if (!mounted) return;
    await _load();
    try {
      await widget.onChanged?.call();
    } catch (_) {
      // the order keeps what it shows; the next live update reads it again
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final items = _items;
    if (_failed) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s['estimatesFailed'], key: const Key('estimates-failed'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
        TextButton(key: const Key('estimates-retry'), onPressed: _load, child: Text(s['retry'])),
      ]);
    }
    if (items == null) return const ZSkeleton(key: Key('estimates-loading'), height: 72);
    final approved = items.where((e) => e.status == EstimateStatus.approved).fold<int>(0, (a, e) => a + e.amountTenge);
    final status = widget.order?.status;
    final work = (status == OrderStatus.arrived || status == OrderStatus.inProgress) &&
            !items.any((e) => e.status == EstimateStatus.proposed) &&
            PartnerAccessScope.of(context).canWriteJob
        ? WorkReportApi.forOrders(widget.api)
        : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (widget.showHeading) OrderHeading(s['estimatesTitle']),
      if (items.isEmpty) Text(s['estimatesNone'], key: const Key('estimates-none'), style: ZV31Text.body.copyWith(color: z.inkMuted)),
      for (final e in items)
        ZV31ListRow(
          key: Key('estimate-${e.id}'),
          title: e.title,
          subtitle: [
            '${e.extra ? s['estimateExtra'] : s['estimateKind']} · ${switch (e.status) {
              EstimateStatus.proposed => s['estimateProposed'],
              EstimateStatus.approved => s['estimateApproved'],
              EstimateStatus.rejected => s['estimateRejected'],
              EstimateStatus.withdrawn => s['estimateWithdrawn'],
            }}',
            if ((e.note ?? '').isNotEmpty) e.note!,
          ].join('\n'),
          leading: const OrderIconTile(Icons.assignment_outlined),
          trailing: formatPrice(e.amountTenge),
          onTap: widget.order == null ? null : () => _open(e),
        ),
      if (approved > 0) Text('${s['estimateTotal']}: $approved ₸', key: const Key('estimates-total'), style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
      if (work != null) ...[
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('estimate-propose'),
          onPressed: () => _propose(work, extra: items.any((e) => e.status == EstimateStatus.approved)),
          child: Text(s['estimateProposeAction']),
        ),
        const SizedBox(height: 12), // the photos heading follows
      ],
    ]);
  }
}
