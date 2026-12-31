/// "1 запись", "2 записи", "5 записей" and their Kazakh and English forms.
String bookingCount(String lang, int n) {
  if (lang == 'kk') return '$n жазба';
  if (lang == 'en') return '$n ${n == 1 ? 'booking' : 'bookings'}';
  final ten = n % 10, hundred = n % 100;
  final word = ten == 1 && hundred != 11
      ? 'запись'
      : (ten >= 2 && ten <= 4 && (hundred < 12 || hundred > 14) ? 'записи' : 'записей');
  return '$n $word';
}
