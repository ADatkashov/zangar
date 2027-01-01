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

/// The short wording for a dispute the company opened: the customer's «the master did not come» would read wrong.
String disputeChipLabel(Strings s, String reason) => s['disputeChip_$reason'];

/// «Клиент» or «Компания»; null when the server does not say who opened it.
String? disputeOpenerLabel(Strings s, String? openedBy) => switch (openedBy) {
  'consumer' => s['disputeClientActor'],
  'business' => s['disputeCompanyActor'],
  _ => null,
};

ZStatusKind disputeStatusKind(DisputeStatus status) => switch (status) {
  DisputeStatus.open => ZStatusKind.pending,
  DisputeStatus.resolved => ZStatusKind.success,
  DisputeStatus.rejected => ZStatusKind.declined,
  DisputeStatus.cancelled => ZStatusKind.neutral,
};
