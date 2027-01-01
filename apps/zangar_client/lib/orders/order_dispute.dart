import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountGlyph;
import '../booking/models.dart';
import '../booking/repository.dart';
import '../ui/strings.dart';
import 'orders_models.dart';

/// A1 (Figma V3.1, client section 26): a dispute on an order that is not finished yet.
/// `actions.dispute` of the order detail covers only completed orders; for an order in progress the
/// server accepts a report while none is open.
bool _inProgress(OrderDetailData d) => d.card.status == BookingStatus.inProgress;

bool _canOpenUnfinished(OrderDetailData d) => _inProgress(d) && d.dispute?.status != 'open';

bool hasOpenWorkDispute(OrderDetailData d) => _inProgress(d) && d.dispute?.status == 'open';

bool hasRejectedWorkDispute(OrderDetailData d) => _inProgress(d) && d.dispute?.status == 'rejected' && !d.actions.estimatePending;

/// The customer refused the master's latest amount and none waits now.
bool _amountRefused(OrderDetailData d) =>
    _inProgress(d) && !d.actions.estimatePending && d.events.where((e) => e.code.startsWith('estimate_')).lastOrNull?.code == 'estimate_rejected';

/// The string key of the tag that stands instead of the order status; null keeps the status.
String? disputeTag(OrderDetailData d) {
  if (hasOpenWorkDispute(d)) return 'orHDisputeOpen';
  if (hasRejectedWorkDispute(d)) return 'a1TagRejected';
  return d.dispute == null && _amountRefused(d) ? 'a1TagRefused' : null;
}

/// The price is what is argued about before the work is over; after it, unfinished work.
DisputeReason disputeReasonFor(BookingStatus status) => status == BookingStatus.inProgress ? DisputeReason.price : DisputeReason.noShow;

/// The string key of the dock button when a new report is the order's next step: support rejected
/// the last one, or the customer refused the master's latest amount.
String? disputeMainCall(OrderDetailData d) {
  if (!_canOpenUnfinished(d) || d.actions.estimatePending) return null;
  if (d.dispute?.status == 'rejected') return 'a1OpenNew';
  return _amountRefused(d) ? 'a1Open' : null;
}

/// Otherwise the report is offered as a row of the order.
bool offersDisputeRow(OrderDetailData d) => _canOpenUnfinished(d) && disputeMainCall(d) == null;

bool _byDecision(OrderDetailData d, String code) => d.dispute?.status == 'resolved' && d.events.any((e) => e.code == code && e.role == 'control');

bool completedByDecision(OrderDetailData d) => _byDecision(d, 'complete');

/// A report that no longer says anything about an unfinished order: withdrawn, or rejected while
/// a new estimate waits for the customer.
bool disputeLeavesOrder(OrderDetailData d) =>
    _inProgress(d) && (d.dispute?.status == 'cancelled' || (d.dispute?.status == 'rejected' && d.actions.estimatePending));

/// The status card's title and text for the A1 states; null keeps the wording of a completed order's report.
(String, String?)? disputeHeadline(Strings s, OrderDetailData d, Dispute? info) {
  final resolution = info?.resolution;
  final decision = resolution == null || resolution.isEmpty ? null : s['a1Decision'].replaceAll('{r}', resolution);
  if (hasOpenWorkDispute(d)) {
    if (info?.openedBy == null) return (s['a1Mine'], s['a1Sub']);
    return info!.byBusiness ? (s['a1Partner'], s['a1PartnerSub']) : (s['a1Mine'], s['a1MineSub']);
  }
  if (completedByDecision(d)) return (s['a1Done'], decision);
  if (_byDecision(d, 'cancel')) return (s['a1Cancelled'], decision);
  if (_inProgress(d) && d.dispute?.status == 'rejected') return (s['a1Kept'], decision);
  return null;
}

/// Reads the order's report from the customer's list whenever the order names another one or a new
/// status; a failed read is asked again with the next re-read of the order.
class DisputeWatch {
  DisputeWatch(this._changed);
  final VoidCallback _changed;
  Dispute? _info;
  String _seen = '';

  Dispute? of(OrderDispute? brief) => _info?.id == brief?.id ? _info : null;

  Future<void> see(BookingApi api, String orderId, OrderDispute? brief) async {
    final seen = brief == null ? '' : '${brief.id}:${brief.status}';
    if (seen == _seen) return;
    _seen = seen;
    if (brief == null) return;
    try {
      _info = (await api.disputes(orderId)).where((d) => d.id == brief.id).firstOrNull;
      _changed();
    } on Object {
      _seen = '';
    }
  }
}

class DisputeTag extends StatelessWidget {
  const DisputeTag(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      key: const Key('history-dispute-tag'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: z.warningBg, borderRadius: BorderRadius.circular(z.radiusTag)),
      child: Text(label, style: ZV31Text.microStrong.copyWith(color: z.warningFg)),
    );
  }
}

class DisputeOpenRow extends StatelessWidget {
  const DisputeOpenRow({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ZV31ListRow(
      key: const Key('history-dispute'),
      leading: AccountGlyph(icon: Icons.report_problem_outlined, color: ZV31.of(context).ink),
      title: s['a1Open'],
      subtitle: s['a1RowSub'],
      onTap: onTap,
    );
  }
}

class DisputeThreadRow extends StatelessWidget {
  const DisputeThreadRow({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ZV31ListRow(
      key: const Key('history-dispute-row'),
      leading: AccountGlyph(icon: Icons.chat_bubble_outline_rounded, color: ZV31.of(context).ink),
      title: s['a1Chat'],
      subtitle: s['thSupport'],
      onTap: onTap,
    );
  }
}
