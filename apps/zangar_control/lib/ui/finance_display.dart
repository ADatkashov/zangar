import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../finance/finance_api.dart';
import 'localization/loc.dart';
import 'section_layout.dart';
import 'strings.dart';

ZStatusKind paymentStatusKind(String status) => switch (status) {
  'succeeded' => ZStatusKind.success,
  'failed' || 'cancelled' => ZStatusKind.declined,
  'refunded' || 'partially_refunded' => ZStatusKind.pending,
  _ => ZStatusKind.confirmed,
};

Widget financeKpi(
  BuildContext context,
  String key,
  String label,
  String value,
  IconData icon,
  Color tint,
) => zKpiTile(context, key, label, value, icon, tint);

Widget financeHeading(BuildContext context, String text, int flex) => Expanded(
  flex: flex,
  child: Text(
    text,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      color: ZangarColors.of(context).muted,
      fontWeight: FontWeight.w600,
    ),
  ),
);
Widget financeCell(
  BuildContext context,
  String text,
  int flex, {
  FontWeight? weight,
}) => Expanded(
  flex: flex,
  child: Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: weight),
  ),
);

/// Methods of a direct payment, in the order of the contract.
const paymentMethods = ['kaspi_qr', 'remote', 'cash', 'card_pos', 'other'];

String _or(Loc l, String key, String fallback) => l[key] == key ? fallback : l[key];

String methodLabel(Loc l, String method) => _or(l, 'pay.method.$method', method);
String roleLabel(Loc l, String role) => _or(l, 'pay.role.$role', role);
String returnStateLabel(Loc l, String state) => _or(l, 'pay.ret.$state', state);

ZStatusKind returnStateKind(String state) => switch (state) {
  'confirmed' => ZStatusKind.success,
  'rejected' => ZStatusKind.declined,
  'cancelled' => ZStatusKind.declined,
  _ => ZStatusKind.pending,
};

/// Status of a payment. A direct payment is only ever «confirmed by» a person, never verified.
String directAwareStatus(Loc l, String status, {String? mode, String? confirmedByRole}) {
  final s = l.base;
  if (mode != 'direct') return paymentStatusLabel(s, status);
  return switch (status) {
    'created' => l['pay.st.created'],
    'processing' => l['pay.st.processing'],
    'succeeded' => confirmedByRole == 'specialist' ? l['pay.st.succeededSpecialist'] : l['pay.st.succeeded'],
    _ => paymentStatusLabel(s, status),
  };
}

/// History entry of a direct payment (`payment.claimed`, ...): the provider wording never applies.
String directEventLabel(Loc l, String type) {
  final name = type.replaceFirst('payment.', '');
  for (final key in ['pay.ev.$name', 'op.ev.$name']) {
    final v = l[key];
    if (v != key) return v;
  }
  return type;
}

/// Whether the platform runs in direct mode. An unanswered or unknown mode keeps the online screens.
Future<bool> isDirectPlatform(FinanceApi? api) async {
  if (api == null) return false;
  try {
    return (await api.paymentMode()).mode == 'direct';
  } on Object {
    return false;
  }
}
