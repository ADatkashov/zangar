import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'amount_format.dart';
import 'strings.dart';

String orderStatusLabel(Strings s, String status) => s['st_$status'];

ZStatusKind orderStatusKind(String status) => switch (status) {
  'pending' => ZStatusKind.pending,
  'completed' => ZStatusKind.success,
  'declined' || 'cancelled' => ZStatusKind.declined,
  'confirmed' => ZStatusKind.confirmed,
  _ => ZStatusKind.neutral,
};

String orderTimestamp(Strings s, DateTime t) {
  String p(int n) => n.toString().padLeft(2, '0');
  return '${p(t.day)}.${p(t.month)}.${t.year}, ${p(t.hour)}:${p(t.minute)}';
}

String orderPrice(Strings s, ControlOrder o) {
  final amount = o.priceFrom;
  if (amount == null) return '—';
  final grouped = groupAmount(amount);
  final symbol = (o.currency ?? 'KZT') == 'KZT' ? '₸' : o.currency!;
  return switch (o.priceType) {
    'fixed' => '$grouped $symbol',
    'from' => '${s['priceFromPrefix']} $grouped $symbol',
    _ => '—',
  };
}

String orderVisitTime(Strings s, ControlOrder o) {
  String p(int n) => n.toString().padLeft(2, '0');
  final mins = o.slotMinutes;
  if (mins == null || mins <= 0) return orderTimestamp(s, o.slot);
  final end = o.slot.add(Duration(minutes: mins));
  final day =
      o.slot.year == DateTime.now().year &&
          o.slot.month == DateTime.now().month &&
          o.slot.day == DateTime.now().day
      ? s['todayWord']
      : '${p(o.slot.day)}.${p(o.slot.month)}.${o.slot.year}';
  return '$day, ${p(o.slot.hour)}:${p(o.slot.minute)} – ${p(end.hour)}:${p(end.minute)}';
}

String orderDuration(Strings s, int? mins) {
  if (mins == null || mins <= 0) return '—';
  final h = mins ~/ 60;
  final m = mins % 60;
  return switch (s.lang) {
    'kk' => m == 0 ? '≈ $h сағ' : '≈ $h сағ $m мин',
    'en' => m == 0 ? '≈ $h ${h == 1 ? 'hour' : 'hours'}' : '≈ $h h $m min',
    _ => m == 0 ? '≈ $h ч' : '≈ $h ч $m мин',
  };
}
