import '../orders/models.dart';
import 'strings.dart';

/// «Пн – Сб, 09:00 – 19:00» when every working day shares the hours (ref 49);
/// null without a schedule or with mixed hours (no fabricated range).
String? specialistScheduleLabel(Strings s, List<WorkDay>? days) {
  final (range, hours) = specialistScheduleParts(s, days);
  return hours == null ? null : '$range, $hours';
}

(String, String?) specialistScheduleParts(Strings s, List<WorkDay>? days) {
  if (days == null || days.isEmpty) return ('—', null);
  final sorted = <WorkDay>[...days]..sort((a, b) => a.weekday.compareTo(b.weekday));
  final uniform = sorted.every((d) => d.start == sorted.first.start && d.end == sorted.first.end);
  final labels = [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']];
  final contiguous = sorted.every((d) => d.weekday == sorted.first.weekday + sorted.indexOf(d));
  final range = contiguous
      ? (sorted.length == 1
            ? labels[sorted.first.weekday - 1]
            : '${labels[sorted.first.weekday - 1]} – ${labels[sorted.last.weekday - 1]}')
      : [for (final d in sorted) labels[d.weekday - 1]].join(', ');
  return (range, uniform ? '${sorted.first.start} – ${sorted.first.end}' : null);
}

String specialistInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return parts.take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
}

/// One decimal of a rating with the locale's separator: «4,9» (RU/KK), «4.9» (EN).
String ratingText(String lang, double value) => value.toStringAsFixed(1).replaceAll('.', lang == 'en' ? '.' : ',');

/// The word that follows an order count («1 заказ», «2 заказа», «5 заказов»).
String activityOrdersWord(Strings s, int n) {
  if (s.lang == 'kk') return s['activityOrder1'];
  if (s.lang == 'en') return n == 1 ? s['activityOrder1'] : s['activityOrder2'];
  return n % 10 == 1 && n % 100 != 11
      ? s['activityOrder1']
      : n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20)
      ? s['activityOrder2']
      : s['activityOrder5'];
}
