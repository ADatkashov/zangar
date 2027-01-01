import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'dispute_detail_screen.dart';
import 'dispute_labels.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

export 'dispute_labels.dart';

/// What the customer said about a completed order: the rating (read-only) and
/// any reports with Control's decision; a dispute card opens its thread detail.
class FeedbackSection extends StatefulWidget {
  const FeedbackSection({super.key, required this.orderId, required this.api, this.orderNumber = '', this.serviceTitle = '', this.priceLabel});
  final String orderId;
  final OrdersApi api;
  final String orderNumber;
  final String serviceTitle;
  final String? priceLabel;

  @override
  State<FeedbackSection> createState() => _FeedbackSectionState();
}

class _FeedbackSectionState extends State<FeedbackSection> with LiveReload<FeedbackSection> {
  OrderFeedback? _data;
  bool _failed = false;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.review, RealtimeTopics.chat};

  @override
  String get liveBookingId => widget.orderId;

  @override
  Future<void> liveReload() async {
    final data = await widget.api.feedback(widget.orderId);
    if (mounted) setState(() { _data = data; _failed = false; });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final d = await widget.api.feedback(widget.orderId);
      if (mounted) setState(() => _data = d);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    if (_failed) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s['feedbackFailed'], key: const Key('feedback-failed'), style: t.bodyMedium?.copyWith(color: z.danger)),
        TextButton(key: const Key('feedback-retry'), onPressed: _load, child: Text(s['retry'])),
      ]);
    }
    final d = _data;
    if (d == null) return const ZSkeleton(key: Key('feedback-loading'), height: 72);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s['feedbackTitle'], style: t.titleMedium),
      const SizedBox(height: ZSpace.sm),
      if (d.isEmpty) Text(s['feedbackNone'], key: const Key('feedback-none'), style: t.bodyMedium?.copyWith(color: z.muted)),
      if (d.review != null)
        ZCard(
          key: const Key('feedback-review'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(
              label: '${s['rating']}: ${d.review!.rating} / 5',
              child: ExcludeSemantics(
                child: Row(children: [for (var i = 1; i <= 5; i++) Icon(i <= d.review!.rating ? Icons.star : Icons.star_border, size: 20)]),
              ),
            ),
            if (d.review!.comment.isNotEmpty) ...[const SizedBox(height: ZSpace.xs), Text(d.review!.comment)],
            const SizedBox(height: ZSpace.xs),
            Text(formatWhen(s.lang, d.review!.createdAt), style: t.bodyMedium?.copyWith(color: z.muted)),
          ]),
        ),
      for (var i = 0; i < d.disputes.length; i++) ...[
        const SizedBox(height: ZSpace.sm),
        ZCard(
          key: Key('feedback-dispute-$i'),
          onTap: d.disputes[i].id.isEmpty
              ? null
              : () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DisputeDetailScreen(
                        api: widget.api,
                        bookingId: widget.orderId,
                        disputeId: d.disputes[i].id,
                        orderNumber: widget.orderNumber,
                        serviceTitle: widget.serviceTitle,
                        priceLabel: widget.priceLabel,
                        reason: d.disputes[i].reason,
                        description: d.disputes[i].description,
                        status: d.disputes[i].status,
                        resolution: d.disputes[i].resolution,
                        createdAt: d.disputes[i].createdAt,
                        resolvedAt: d.disputes[i].resolvedAt,
                        openedBy: d.disputes[i].openedBy,
                      ),
                    ),
                  );
                  if (mounted) await _load();
                },
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              d.disputes[i].openedBy == 'business' ? disputeChipLabel(s, d.disputes[i].reason) : disputeReasonLabel(s, d.disputes[i].reason),
              style: t.titleSmall,
            ),
            if (disputeOpenerLabel(s, d.disputes[i].openedBy) case final opener?)
              Text('${s['disputeOpenedBy']}: $opener', key: Key('feedback-dispute-opener-$i'), style: t.bodyMedium?.copyWith(color: z.muted)),
            const SizedBox(height: ZSpace.xs),
            Text(d.disputes[i].description),
            const SizedBox(height: ZSpace.xs),
            Text(
              switch (d.disputes[i].status) {
                DisputeStatus.open => s['disputeOpen'],
                DisputeStatus.resolved => s[d.disputes[i].openedBy == 'business' ? 'disputeResolvedNeutral' : 'disputeResolved'],
                DisputeStatus.rejected => s['disputeRejected'],
                DisputeStatus.cancelled => s['disputeCancelled'],
              },
              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            if ((d.disputes[i].resolution ?? '').isNotEmpty) Text(d.disputes[i].resolution!),
          ]),
        ),
      ],
    ]);
  }
}
