import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  test('words equal the CLDR data for every weekday and month in every language', () async {
    await initializeDateFormatting();
    for (final language in ['ru', 'kk', 'en']) {
      for (var month = 1; month <= 12; month++) {
        final date = DateTime(2026, month, 3);
        expect(zDayMonth(date, language), DateFormat('d MMMM', language).format(date), reason: language);
      }
      for (var day = 1; day <= 7; day++) {
        final date = DateTime(2026, 6, day);
        expect(zWeekdayShort(date, language), DateFormat('E', language).format(date), reason: language);
      }
    }
  });

  test('capitalization, clock padding and the fallback language', () {
    final sunday = DateTime(2026, 6, 7, 9, 5); // a Sunday
    expect(zWeekdayShort(sunday, 'kk', capitalized: true), 'Жс');
    expect(zClock(sunday), '09:05');
    expect(zDayMonth(sunday, 'de'), '7 июня');
  });
}
