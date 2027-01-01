import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'strings.dart';

String disputeReasonLabel(Strings s, String reason) => switch (reason) {
  'price' => s['reasonPrice'],
  'quality' => s['reasonQuality'],
  'no_show' => s['reasonNoShow'],
  'damage' => s['reasonDamage'],
  _ => s['reasonOther'],
};

String disputeStatusLabel(Strings s, DisputeStatus status) => switch (status) {
  DisputeStatus.open => s['disputeOpenShort'],
  DisputeStatus.resolved => s['disputeResolvedShort'],
  DisputeStatus.rejected => s['disputeRejectedShort'],
  DisputeStatus.cancelled => s['disputeCancelledShort'],
};

ZStatusKind disputeStatusKind(DisputeStatus status) => switch (status) {
  DisputeStatus.open => ZStatusKind.pending,
  DisputeStatus.resolved => ZStatusKind.success,
  DisputeStatus.rejected => ZStatusKind.declined,
  DisputeStatus.cancelled => ZStatusKind.neutral,
};
