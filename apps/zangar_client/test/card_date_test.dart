import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_client/orders/card_date.dart';
import 'package:zangar_client/ui/strings.dart';

void main() {
  final now = DateTime(2027, 1, 1, 23, 50);

  test('order card time: today, tomorrow, a weekday with the short month, the year once it differs', () {
    String at(String lang, DateTime d) => cardSlotText(Strings(lang), d, now: now);
    expect(at('ru', DateTime(2027, 1, 1, 14)), 'Сегодня, 14:00');
    // Ten minutes later on the wall clock, but the next calendar day.
    expect(at('ru', DateTime(2027, 1, 2, 0, 0)), 'Завтра, 00:00');
    expect(at('ru', DateTime(2027, 1, 9, 11)), 'Сб 9 янв, 11:00');
    expect(at('ru', DateTime(2026, 12, 7, 14)), 'Пн 7 дек 2026, 14:00');
    expect(at('en', DateTime(2027, 1, 1, 14)), 'Today, 14:00');
    expect(at('en', DateTime(2027, 1, 9, 11)), 'Sat Jan 9, 11:00');
    expect(at('kk', DateTime(2027, 1, 2, 9, 5)), 'Ертең, 09:05');
    expect(at('kk', DateTime(2027, 1, 9, 11)), 'Сб 9 қаң, 11:00');
  });
}
