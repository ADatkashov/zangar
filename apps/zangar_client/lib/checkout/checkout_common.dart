import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatDay, formatDayShort, formatPrice, formatTime, weekdayShort;

/// "от 6 000 ₸" / "6 000 ₸" / "Договорная" / "После диагностики": the price exactly as the server's snapshot or the offer says it.
String priceLabel(Strings s, String? type, int? tenge) {
  switch (type) {
    case 'negotiable':
      return s['coPriceNegotiable'];
    case 'after_diagnostics':
      return s['coPriceDiagnostics'];
    case 'fixed':
      return tenge == null ? s['coPriceNegotiable'] : formatPrice(tenge);
    default:
      return tenge == null ? s['coPriceNegotiable'] : s['priceFrom'].replaceAll('{p}', formatPrice(tenge));
  }
}

/// "11 дек · 14:00 – 15:00" in the city's wall-clock time.
String slotRangeLabel(Strings s, DateTime slot, int minutes) =>
    '${formatDay(s.lang, DateTime(slot.year, slot.month, slot.day))} · ${formatTime(slot)} – ${formatTime(slot.add(Duration(minutes: minutes)))}';

/// "Сегодня, 11 дек." / "Завтра, 12 дек." / "Пн, 16 дек.": the date half of [whenLabel], shown on its own pill in the reference.
String dateLabel(Strings s, DateTime slot, DateTime today) {
  final d = DateTime(slot.year, slot.month, slot.day);
  final diff = d.difference(today).inDays;
  final dayName = diff == 0 ? s['coToday'] : diff == 1 ? s['coTomorrow'] : weekdayShort(s.lang, d);
  return '$dayName, ${formatDayShort(s.lang, d)}';
}

/// "14:00 – 15:00": the time half of [whenLabel], shown on its own pill in the reference.
String timeRangeLabel(DateTime slot, int minutes) {
  final end = slot.add(Duration(minutes: minutes));
  return '${formatTime(slot)} – ${formatTime(end)}';
}

/// "Сегодня, 11 дек., 14:00 – 15:00" in the city's wall-clock time (reference 32's value format).
String whenLabel(Strings s, DateTime slot, int minutes, DateTime today) => '${dateLabel(s, slot, today)}, ${timeRangeLabel(slot, minutes)}';

Widget? networkImage(String? url, {String? cacheKey}) =>
    url == null ? null : CachedNetworkImage(imageUrl: url, cacheKey: cacheKey, fit: BoxFit.cover, errorWidget: (_, _, _) => const SizedBox.shrink());
