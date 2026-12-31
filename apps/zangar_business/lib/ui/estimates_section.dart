import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'estimate_detail_screen.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';
import 'price_format.dart';

/// What the specialist proposed on site and what the customer decided. Read-only: the partner never changes a price here.
class EstimatesSection extends StatefulWidget {
  const EstimatesSection({super.key, required this.orderId, required this.api, this.order});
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final items = _items;
    if (_failed) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s['estimatesFailed'], key: const Key('estimates-failed'), style: t.bodyMedium?.copyWith(color: z.danger)),
        TextButton(key: const Key('estimates-retry'), onPressed: _load, child: Text(s['retry'])),
      ]);
    }
    if (items == null) return const ZSkeleton(key: Key('estimates-loading'), height: 72);
    final approved = items.where((e) => e.status == EstimateStatus.approved).fold<int>(0, (a, e) => a + e.amountTenge);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s['estimatesTitle'], style: t.titleMedium),
      const SizedBox(height: ZSpace.sm),
      if (items.isEmpty) Text(s['estimatesNone'], key: const Key('estimates-none'), style: t.bodyMedium?.copyWith(color: z.muted)),
      for (final e in items)
        Padding(
          padding: const EdgeInsets.only(bottom: ZSpace.sm),
          child: ZCard(
            key: Key('estimate-${e.id}'),
            onTap: widget.order == null
                ? null
                : () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => EstimateDetailScreen(api: widget.api, order: widget.order!, estimate: e)),
                    );
                    if (mounted) await _load();
                  },
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(e.title, style: t.titleSmall)),
                Text(formatPrice(e.amountTenge), style: t.titleSmall),
              ]),
              const SizedBox(height: ZSpace.xs),
              Text(
                '${e.extra ? s['estimateExtra'] : s['estimateKind']} · ${switch (e.status) {
                  EstimateStatus.proposed => s['estimateProposed'],
                  EstimateStatus.approved => s['estimateApproved'],
                  EstimateStatus.rejected => s['estimateRejected'],
                  EstimateStatus.withdrawn => s['estimateWithdrawn'],
                }}',
                style: t.bodyMedium?.copyWith(color: z.muted, fontWeight: FontWeight.w600),
              ),
              if ((e.note ?? '').isNotEmpty) ...[const SizedBox(height: ZSpace.xs), Text(e.note!)],
            ]),
          ),
        ),
      if (approved > 0) Text('${s['estimateTotal']}: $approved ₸', key: const Key('estimates-total'), style: t.titleSmall),
    ]);
  }
}
