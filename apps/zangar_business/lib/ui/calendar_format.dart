import 'package:material_ui/material_ui.dart';

import '../orders/models.dart';
import 'strings.dart';

/// Calendar arithmetic by date fields, never by durations.
DateTime addDays(DateTime day, int days) => DateTime(day.year, day.month, day.day + days);

DateTime mondayOf(DateTime day) => addDays(day, 1 - day.weekday);

String clockText(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Null when the order carries no duration snapshot: an end is never invented.
DateTime? endOf(Order order) => order.slotMinutes == null ? null : order.slot.add(Duration(minutes: order.slotMinutes!));

List<String> shortWeekdays(Strings s) => [for (final key in const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun']) s[key]];

/// «30 декабря», "December 30".
String dayAndMonth(Strings s, DateTime day) => switch (s.lang) {
  'en' => '${monthsFullEn[day.month - 1]} ${day.day}',
  'kk' => '${day.day} ${monthsFullKk[day.month - 1]}',
  _ => '${day.day} ${monthsFullRu[day.month - 1]}',
};

/// «Декабрь 2026», without the trailing «г.» of the platform format.
String monthAndYear(BuildContext context, DateTime day) {
  final text = MaterialLocalizations.of(context).formatMonthYear(day).replaceFirst(RegExp(r'\s*[гж]\.$'), '');
  return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

/// «Ерлан С.»: the first name and the initial of the next one.
String shortName(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.length < 2 ? name.trim() : '${parts.first} ${String.fromCharCode(parts[1].runes.first)}.';
}
