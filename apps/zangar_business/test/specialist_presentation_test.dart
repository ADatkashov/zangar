import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/models.dart';
import 'package:zangar_business/ui/specialist_presentation.dart';
import 'package:zangar_business/ui/strings.dart';

void main() {
  test('specialist initials use up to two Unicode code points', () {
    expect(specialistInitials('  '), '?');
    expect(specialistInitials(' әлия  қасым А.'), 'ӘҚ');
    expect(specialistInitials('🚲 Bike'), '🚲B');
  });

  test('working hours summarize only uniform days and keep the input order', () {
    const mon = WorkDay(weekday: 1, start: '09:00', end: '17:00');
    const tue = WorkDay(weekday: 2, start: '09:00', end: '17:00');
    const wed = WorkDay(weekday: 3, start: '09:00', end: '17:00');
    const fri = WorkDay(weekday: 5, start: '08:00', end: '17:00');
    for (final lang in ['ru', 'kk', 'en']) {
      final s = Strings(lang);
      expect(specialistScheduleLabel(s, []), isNull);
      expect(specialistScheduleLabel(s, [mon, fri]), isNull);
      expect(specialistScheduleLabel(s, const [tue, mon]), "${s['mon']} – ${s['tue']}, 09:00 – 17:00");
      expect(specialistScheduleLabel(s, [wed, mon]), "${s['mon']}, ${s['wed']}, 09:00 – 17:00");
    }
  });
}
