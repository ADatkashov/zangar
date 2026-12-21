import '../orders/models.dart';
import 'strings.dart';

/// «Пн – Сб, 09:00 – 19:00» when every working day shares the hours (ref 49);
/// null without a schedule or with mixed hours (no fabricated range).
String? specialistScheduleLabel(Strings s, List<WorkDay>? days) {
  if (days == null || days.isEmpty) return null;
  final sorted = <WorkDay>[...days]..sort((a, b) => a.weekday.compareTo(b.weekday));
  if (!sorted.every((d) => d.start == sorted.first.start && d.end == sorted.first.end)) return null;
  final labels = [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']];
  final contiguous = sorted.every((d) => d.weekday == sorted.first.weekday + sorted.indexOf(d));
  final range = contiguous
      ? (sorted.length == 1
            ? labels[sorted.first.weekday - 1]
            : '${labels[sorted.first.weekday - 1]} – ${labels[sorted.last.weekday - 1]}')
      : [for (final d in sorted) labels[d.weekday - 1]].join(', ');
  return '$range, ${sorted.first.start} – ${sorted.first.end}';
}

String specialistInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return parts.take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
}
