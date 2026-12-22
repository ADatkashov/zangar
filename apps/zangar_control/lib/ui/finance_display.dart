import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'section_layout.dart';

String financeMoney(int? v) {
  if (v == null) return "—";
  final digits = v.abs().toString();
  final buf = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
    buf.write(digits[i]);
  }
  return '$buf ₸';
}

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
