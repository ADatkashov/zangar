import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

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

Widget financeKpi(BuildContext context, String key, String label, String value, IconData icon, Color tint) {
  final t = Theme.of(context).textTheme;
  final z = ZangarColors.of(context);
  return Padding(
    padding: const EdgeInsets.only(right: ZSpace.md),
    child: SizedBox(
      width: 230,
      child: ZCard(
        key: Key(key),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 21, color: tint),
            ),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: t.bodySmall?.copyWith(color: z.muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    value,
                    style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget financeHeading(BuildContext context, String text, int flex) => Expanded(
  flex: flex,
  child: Text(
    text,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted, fontWeight: FontWeight.w600),
  ),
);
Widget financeCell(BuildContext context, String text, int flex, {FontWeight? weight}) => Expanded(
  flex: flex,
  child: Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: weight),
  ),
);
