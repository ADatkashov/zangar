import 'strings.dart';

const _weekdaysLongRu = [
  'Понедельник',
  'Вторник',
  'Среда',
  'Четверг',
  'Пятница',
  'Суббота',
  'Воскресенье',
];
const _weekdaysLongKk = [
  'Дүйсенбі',
  'Сейсенбі',
  'Сәрсенбі',
  'Бейсенбі',
  'Жұма',
  'Сенбі',
  'Жексенбі',
];
const _weekdaysLongEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Full weekday name followed by the long date: «Четверг, 11 декабря».
String formatWeekdayDate(String lang, DateTime t) {
  final names = lang == 'kk'
      ? _weekdaysLongKk
      : lang == 'en'
      ? _weekdaysLongEn
      : _weekdaysLongRu;
  return '${names[t.weekday - 1]}, ${formatDayLong(lang, t)}';
}

/// Week range with the year of its last day: «8 – 14 декабря 2026».
String formatWeekRange(String lang, DateTime first, DateTime last) {
  final end = '${formatDayLong(lang, last)} ${last.year}';
  return first.month == last.month
      ? '${first.day} – $end'
      : '${formatDayLong(lang, first)} – $end';
}

/// «3 заказа» with the Russian plural rule; kk has no plural, en is one/many.
String formatOrdersCount(Strings s, int n) {
  final few = n % 10 >= 2 && n % 10 <= 4 && !(n % 100 >= 12 && n % 100 <= 14);
  final key = n == 1 || (s.lang == 'ru' && n % 10 == 1 && n % 100 != 11)
      ? 'ordersCountOne'
      : (s.lang == 'ru' && few)
      ? 'ordersCountFew'
      : 'ordersCountMany';
  return s[key].replaceAll('{n}', '$n');
}
