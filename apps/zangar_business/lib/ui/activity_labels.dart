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
