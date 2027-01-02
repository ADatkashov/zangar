import 'plural.dart';
import 'strings.dart';

const _weekdaysLongRu = ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'];
const _weekdaysLongKk = ['Дүйсенбі', 'Сейсенбі', 'Сәрсенбі', 'Бейсенбі', 'Жұма', 'Сенбі', 'Жексенбі'];
const _weekdaysLongEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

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
  return first.month == last.month ? '${first.day} – $end' : '${formatDayLong(lang, first)} – $end';
}

/// «3 заказа»: plural form by locale (see [StringsPlural.plural]).
String formatOrdersCount(Strings s, int n) => s.plural('ordersCount', n);

/// Full weekday name alone (Monday = 1).
String formatWeekdayName(String lang, int weekday) => (lang == 'kk'
    ? _weekdaysLongKk
    : lang == 'en'
    ? _weekdaysLongEn
    : _weekdaysLongRu)[weekday - 1];

/// Month in the nominative, for the day-view header (January = 1).
String monthName(String lang, int month) => switch (lang) {
  'kk' => const [
    'Қаңтар',
    'Ақпан',
    'Наурыз',
    'Сәуір',
    'Мамыр',
    'Маусым',
    'Шілде',
    'Тамыз',
    'Қыркүйек',
    'Қазан',
    'Қараша',
    'Желтоқсан',
  ],
  'en' => const [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ],
  _ => const [
    'Январь',
    'Февраль',
    'Март',
    'Апрель',
    'Май',
    'Июнь',
    'Июль',
    'Август',
    'Сентябрь',
    'Октябрь',
    'Ноябрь',
    'Декабрь',
  ],
}[month - 1];
