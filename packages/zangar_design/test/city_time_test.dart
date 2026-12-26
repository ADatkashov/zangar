import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  setUp(CityTime.reset);

  test('the wall clock the server wrote is kept, whatever the phone zone', () {
    expect(CityTime.parse('2026-12-20T09:30:00+05:00'), DateTime(2026, 12, 20, 9, 30));
    expect(CityTime.parse('2026-12-20T09:30'), DateTime(2026, 12, 20, 9, 30));
  });

  test('a UTC instant is shown in the city', () {
    expect(CityTime.parse('2026-12-20T23:30:00Z'), DateTime(2026, 12, 21, 4, 30));
    expect(CityTime.parse('2026-12-20T23:30:00.123456+00:00'), DateTime(2026, 12, 21, 4, 30));
  });

  test('the offset is the one the server states', () {
    CityTime.parse('2026-12-20T09:30:00+06:00');
    expect(CityTime.offset, const Duration(hours: 6));
    expect(CityTime.parse('2026-12-20T03:00:00Z'), DateTime(2026, 12, 20, 9));
    expect(CityTime.toWire(DateTime(2026, 12, 20, 9, 5)), '2026-12-20T09:05:00+06:00');
    expect(CityTime.fromInstant(DateTime.utc(2026, 12, 20, 20)), DateTime(2026, 12, 21, 2));
  });

  test('not a timestamp', () {
    expect(CityTime.tryParse('soon'), isNull);
    expect(CityTime.tryParse(null), isNull);
    expect(() => CityTime.parse('2026-12-20'), throwsFormatException);
  });
}
