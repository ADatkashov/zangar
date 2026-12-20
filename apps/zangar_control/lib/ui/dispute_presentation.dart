import 'package:zangar_design/zangar_design.dart';

import '../disputes/models.dart';
import 'amount_format.dart';
import 'strings.dart';

String reasonLabel(Strings s, String reason) => switch (reason) {
  'price' => s['reasonPrice'],
  'quality' => s['reasonQuality'],
  'no_show' => s['reasonNoShow'],
  'damage' => s['reasonDamage'],
  _ => s['reasonOther'],
};

(ZStatusKind, String) disputeBadge(Strings s, Dispute d) => switch (d.status) {
  DisputeStatus.resolved => (ZStatusKind.success, s['dspResolved']),
  DisputeStatus.rejected => (ZStatusKind.declined, s['dspRejected']),
  DisputeStatus.cancelled => (ZStatusKind.neutral, s['dspCancelled']),
  DisputeStatus.open => (ZStatusKind.pending, s['dspOpen']),
};

String disputePrice(Strings s, Dispute d) {
  final amount = d.priceFrom;
  if (amount == null) return '—';
  final symbol = (d.currency ?? 'KZT') == 'KZT' ? '₸' : d.currency!;
  final grouped = groupAmount(amount);
  return d.priceType == 'from'
      ? '${s['priceFromPrefix']} $grouped $symbol'
      : '$grouped $symbol';
}
