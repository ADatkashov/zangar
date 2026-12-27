import 'package:zangar_design/zangar_design.dart';

import '../support/support_api.dart';
import 'strings.dart';

String categoryLabel(Strings s, String c) => switch (c) {
  'order' => s['catOrder'],
  'payment' => s['catPayment'],
  'app' => s['catApp'],
  _ => s['catOther'],
};

(ZStatusKind, String) supportBadge(Strings s, SupportRequest r) =>
    r.status == 'answered' ? (ZStatusKind.confirmed, s['supStAnswered']) : (ZStatusKind.pending, s['supStOpen']);
