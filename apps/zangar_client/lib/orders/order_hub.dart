import 'package:material_ui/material_ui.dart';
import 'package:zangar_calendar/zangar_calendar.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart';
import '../checkout/checkout_common.dart' show priceLabel;
import '../ui/strings.dart';
import '../ui/text_fit.dart';
import '../ui/strings_booking.dart' show formatPrice, formatTime;
import 'order_dispute.dart';
import 'order_parts.dart';
import 'orders_models.dart';
import 'orders_widgets.dart';

/// V3.1 «Order hub»: the status card. The headline follows what the server said about the order.
class OrderStatusCard extends StatelessWidget {
  const OrderStatusCard({super.key, required this.detail, this.disputeInfo});
  final OrderDetailData detail;

  /// The dispute as the disputes list tells it (who opened it, the decision); null while unknown.
  final Dispute? disputeInfo;

  (String, String?) _headline(Strings s) {
    final o = detail.card;
    final dispute = detail.dispute;
    if (dispute != null && !disputeLeavesOrder(detail)) {
      return disputeHeadline(s, detail, disputeInfo) ?? (
        s[switch (dispute.status) { 'resolved' => 'fbDisputeResolved', 'rejected' => 'fbDisputeRejected', 'cancelled' => 'fbDisputeCancelled', _ => 'orHDisputeOpen' }],
        null,
      );
    }
    if (detail.actions.estimatePending) return (s['hubEstimate'], s['hubEstimateSub']);
    if (detail.actions.confirmCompletion) return (s['hubResult'], s['hubResultSub']);
    final planned = s['hubPlanned'].replaceAll('{t}', dateTimeText(s, o.slot));
    return switch (o.status) {
      BookingStatus.pending => (
          s['hubPending'],
          o.decisionDeadline == null ? s['hubPendingSub'] : s['hubPendingUntil'].replaceAll('{t}', formatTime(o.decisionDeadline!)),
        ),
      BookingStatus.confirmed => (s['hubConfirmed'], planned),
      BookingStatus.assigned || BookingStatus.accepted => (s['hubAssigned'], planned),
      BookingStatus.enRoute => (s['hubEnRoute'], planned),
      BookingStatus.arrived => (s['hubArrived'], null),
      BookingStatus.inProgress => (s['hubInProgress'], null),
      BookingStatus.completed => (s['hubDone'], null),
      BookingStatus.cancelled => (s['hubCancelled'], o.cancelReason?.isNotEmpty == true ? s['orReasonLine'].replaceAll('{r}', o.cancelReason!) : null),
      BookingStatus.declined => (s['hubDeclined'], o.autoDeclined ? s['orAutoDeclined'] : null),
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final o = detail.card;
    final (title, body) = _headline(s);
    final fromDispute = detail.dispute != null && !disputeLeavesOrder(detail);
    final stages = o.stages;
    final reached = stages.lastIndexWhere((e) => e.done || e.current);
    final shown = stages.indexWhere((e) => e.current);
    final tag = disputeTag(detail);
    final label = detail.dispute?.status == 'open' || hasRejectedWorkDispute(detail) || stages.isEmpty || reached < 0 ? null : s['hubStage_${stages[shown < 0 ? reached : shown].code}'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (tag != null) DisputeTag(s[tag]) else OrderStatusBadge(status: o.status),
            const SizedBox(height: 8),
            Semantics(header: true, child: Text(title, key: fromDispute ? const Key('history-dispute-state') : null, style: ZV31Text.headline.copyWith(color: z.ink))),
            if (body != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(body, style: ZV31Text.body.copyWith(color: z.inkMuted))),
            if (detail.completionConfirmedAt != null)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(s['orHConfirmed'], key: const Key('history-confirmed'), style: ZV31Text.bodyStrong.copyWith(color: z.ink))),
            if (label != null) ...[
              const SizedBox(height: 12),
              ExcludeSemantics(
                child: Row(children: [
                  for (var i = 0; i < stages.length; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(child: Container(height: 6, decoration: ShapeDecoration(color: i <= reached ? z.primary : z.surfaceAlt, shape: const StadiumBorder()))),
                  ],
                ]),
              ),
              const SizedBox(height: 8),
              Text(label, style: ZV31Text.microStrong.copyWith(color: z.inkMuted)),
            ],
          ]),
        ),
      ),
      if (const {BookingStatus.confirmed, BookingStatus.assigned, BookingStatus.accepted}.contains(o.status))
        BookingCalendarButton(title: o.serviceTitle, start: o.slot, end: o.slotEnd),
    ]);
  }
}

/// Service, time, address and price of the order.
class OrderFactsCard extends StatelessWidget {
  const OrderFactsCard({super.key, required this.order, this.decided = false});
  final OrderCardData order;

  /// The amount was set by support's decision of a dispute.
  final bool decided;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final o = order;
    final fixed = o.tab == OrdersTab.completed && o.finalPrice != null;
    Widget line(String label, String value, {bool total = false}) {
      final labelStyle = total ? ZV31Text.subtitle.copyWith(color: z.ink) : ZV31Text.body.copyWith(color: z.inkMuted);
      final valueStyle = (total ? ZV31Text.title : ZV31Text.bodyStrong).copyWith(color: z.ink);
      final labelMax = total ? 200.0 : 140.0;
      return MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: LayoutBuilder(builder: (context, box) {
            final beside = wordsFit(context, [label], labelStyle, labelMax) &&
                wordsFit(context, [value], valueStyle, box.maxWidth - 12 - lineWidth(context, label, labelStyle).clamp(0, labelMax));
            if (!beside) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(label, style: labelStyle), Text(value, style: valueStyle)]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ConstrainedBox(constraints: BoxConstraints(maxWidth: labelMax), child: Text(label, style: labelStyle)),
              const SizedBox(width: 12),
              Expanded(child: Text(value, textAlign: TextAlign.end, style: valueStyle)),
            ]);
          }),
        ),
      );
    }

    return Card(
      key: const Key('history-service-card'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(children: [
          line(s['hubService'], o.serviceTitle),
          line(s['hubWhen'], dateTimeText(s, o.slot)),
          if (o.street.trim().isNotEmpty) line(s['hubAddress'], o.address),
          line(s[fixed ? (decided ? 'a1DecidedSum' : 'hubFinalPrice') : 'hubPrice'], fixed ? formatPrice(o.finalPrice! - o.discountTenge) : priceLabel(s, o.priceType, o.priceFrom), total: true),
        ]),
      ),
    );
  }
}

/// The master of the order: initials and name, as the server returned them.
class OrderMasterRow extends StatelessWidget {
  const OrderMasterRow({super.key, required this.master});
  final OrderMasterInfo master;

  @override
  Widget build(BuildContext context) {
    return ZV31ListRow(
      title: master.name,
      subtitle: master.specialty,
      leading: OrderAvatar(name: master.name),
    );
  }
}
