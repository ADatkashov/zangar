/// Date and time text shared by the apps. Words are the Unicode CLDR ones (the same as `intl` and
/// `flutter_localizations` give, checked by `dates_test.dart`), so no locale initialization is needed.
/// An unknown language falls back to Russian, as the apps' own tables do. No time zone conversion.
library;

const _weekdays = {
  'ru': ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'],
  'kk': ['дс', 'сс', 'ср', 'бс', 'жм', 'сб', 'жс'],
  'en': ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
};

/// Months as written after a day number (genitive in Russian).
const _months = {
  'ru': [
    'января', 'февраля', 'марта', 'апреля', 'мая', 'июня', //
    'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
  ],
  'kk': [
    'қаңтар', 'ақпан', 'наурыз', 'сәуір', 'мамыр', 'маусым', //
    'шілде', 'тамыз', 'қыркүйек', 'қазан', 'қараша', 'желтоқсан',
  ],
  'en': [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ],
};

/// Short weekday name; `capitalized` is for column headers ("Пн", "Жс").
String zWeekdayShort(DateTime date, String language, {bool capitalized = false}) {
  final name = (_weekdays[language] ?? _weekdays['ru']!)[date.weekday - 1];
  return capitalized ? name[0].toUpperCase() + name.substring(1) : name;
}

/// Day and month: "3 марта", "3 наурыз", "3 March".
String zDayMonth(DateTime date, String language) =>
    '${date.day} ${(_months[language] ?? _months['ru']!)[date.month - 1]}';

/// 24-hour clock: "09:05".
String zClock(DateTime time) => '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
