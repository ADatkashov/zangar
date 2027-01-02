import 'package:zangar_design/zangar_design.dart' show zWeekdayShort;

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatTime;

/// Months without the abbreviation dot, as the V3.1 order cards write them (127:104109).
const _months = {
  'ru': ['янв', 'фев', 'мар', 'апр', 'мая', 'июн', 'июл', 'авг', 'сен', 'окт', 'ноя', 'дек'],
  'kk': ['қаң', 'ақп', 'нау', 'сәу', 'мам', 'мау', 'шіл', 'там', 'қыр', 'қаз', 'қар', 'жел'],
  'en': ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
};

/// "12 ноя" / "Nov 12".
String cardDay(String lang, DateTime d) {
  final l = _months.containsKey(lang) ? lang : 'ru';
  return l == 'en' ? '${_months[l]![d.month - 1]} ${d.day}' : '${d.day} ${_months[l]![d.month - 1]}';
}

/// The visit time of an order card: "Сегодня, 14:00", "Завтра, 11:00", otherwise "Сб 2 янв, 11:00" (with the year
/// once it is not the current one). [slot] and [now] are wall-clock times of the service city.
String cardSlotText(Strings s, DateTime slot, {required DateTime now}) {
  // Calendar days, not 24-hour spans.
  final days = DateTime.utc(slot.year, slot.month, slot.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  final day = switch (days) {
    0 => s['coToday'],
    1 => s['coTomorrow'],
    _ => '${zWeekdayShort(slot, s.lang, capitalized: true)} ${cardDay(s.lang, slot)}${slot.year == now.year ? '' : ' ${slot.year}'}',
  };
  return '$day, ${formatTime(slot)}';
}
