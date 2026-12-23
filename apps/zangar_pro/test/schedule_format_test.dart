import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_pro/ui/schedule_format.dart';
import 'package:zangar_pro/ui/strings.dart';

void main() {
  test('orders count plural per language', () {
    final ru = Strings('ru');
    expect(formatOrdersCount(ru, 1), '1 заказ');
    expect(formatOrdersCount(ru, 3), '3 заказа');
    expect(formatOrdersCount(ru, 5), '5 заказов');
    expect(formatOrdersCount(ru, 11), '11 заказов');
    expect(formatOrdersCount(ru, 21), '21 заказ');
    expect(formatOrdersCount(ru, 0), '0 заказов');
    expect(formatOrdersCount(Strings('en'), 1), '1 job');
    expect(formatOrdersCount(Strings('en'), 3), '3 jobs');
    expect(formatOrdersCount(Strings('kk'), 3), '3 тапсырыс');
  });

  test('weekday date and week range', () {
    expect(
      formatWeekdayDate('ru', DateTime(2026, 12, 11)),
      'Пятница, 11 декабря',
    );
    expect(
      formatWeekRange('ru', DateTime(2026, 12, 8), DateTime(2026, 12, 14)),
      '8 – 14 декабря 2026',
    );
  });
}
