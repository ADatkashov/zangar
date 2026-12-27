import 'strings.dart';

/// «Декабрь 2026», the month title of the busy calendar.
String monthLabel(String lang, DateTime month) {
  final months = switch (lang) {
    'kk' => monthsKk,
    'en' => monthsEn,
    _ => monthsRu,
  };
  return '${months[month.month - 1]} ${month.year}';
}

/// «14 – 20 декабря 2026», the week title of the busy calendar.
String weekLabel(String lang, DateTime start) {
  final end = start.add(const Duration(days: 6));
  final months = switch (lang) {
    'kk' => monthsKk,
    'en' => monthsEn,
    _ => monthsRu,
  };
  if (start.month == end.month && start.year == end.year) {
    return '${start.day} – ${end.day} ${months[start.month - 1]} ${start.year}';
  }
  return '${formatDay(lang, start)} – ${formatDay(lang, end)}';
}
