import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_calendar/zangar_calendar.dart';
import 'package:zangar_design/zangar_design.dart';

void main() {
  test('booked wall time uses service offset and no private order fields', () {
    addTearDown(CityTime.reset);
    final start = CityTime.parse('2032-01-01T00:30:00+05:00');
    expect(calendarEvent('Service', start, start.add(const Duration(hours: 1))), {
      'title': 'Service',
      'start': DateTime.utc(2031, 12, 31, 19, 30).millisecondsSinceEpoch,
      'end': DateTime.utc(2031, 12, 31, 20, 30).millisecondsSinceEpoch,
    });
    expect(calendarEvent('Service', start, null), isNull);
    expect(calendarEvent('Service', start, start), isNull);
  });

  testWidgets('calendar opens on tap and unavailable editor is recoverable', (t) async {
    const channel = MethodChannel('kz.zangar/calendar');
    final calls = <MethodCall>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return false;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final start = CityTime.now().add(const Duration(days: 2));
    await t.pumpWidget(MaterialApp(home: Scaffold(body: BookingCalendarButton(
      title: 'Service', start: start, end: start.add(const Duration(hours: 1)),
    ))));
    expect(calls, isEmpty);
    await t.tap(find.byKey(const Key('booking-calendar')));
    await t.pumpAndSettle();
    expect(calls.single.method, 'edit');
    expect(find.text('Calendar editor unavailable'), findsOneWidget);
  });
}
