import 'package:zangar_business/ui/specialist_presentation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/activity_intervals.dart';
import 'package:zangar_business/orders/models.dart';

Order visit(int hour, int? duration, {String specialist = 'a', OrderStatus status = OrderStatus.confirmed}) => Order(
  id: '$specialist-$hour',
  status: status,
  serviceTitle: 'Test',
  slot: DateTime(2026, 1, 2, hour),
  slotMinutes: duration,
  street: 'Test',
  apartment: '1',
  version: 1,
  specialistId: specialist,
);

void main() {
  test('activity duration preserves long, compact and mixed units', () {
    expect(activityDuration('ru', 60), '1 час');
    expect(activityDuration('ru', 120), '2 часа');
    expect(activityDuration('ru', 660), '11 часов');
    expect(activityDuration('ru', 120, compact: true), '2 ч');
    expect(activityDuration('kk', 75), '1 сағ 15 мин');
    expect(activityDuration('kk', 60, compact: true), '1 сағ');
    expect(activityDuration('en', 60), '1 hour');
    expect(activityDuration('en', 120), '2 hours');
    expect(activityDuration('en', 60, compact: true), '1 h');
    expect(activityDuration('en', 15), '15 min');
  });

  test('grouping keeps only the selected specialist', () {
    final mine = visit(9, 30);
    final grouped = activityByDay([mine, visit(10, 45, specialist: 'b')], 'a');
    expect(grouped, {
      DateTime(2026, 1, 2): [mine],
    });
  });
  test('overlap is counted once and clipped at the working window', () {
    final result = busyIntervals([visit(10, 180), visit(8, 180), visit(15, 120)], 540, 960);
    expect(result.busy, [(540, 780), (900, 960)]);
    expect(result.known, isTrue);
  });
  test('missing duration affects availability only for occupying visits', () {
    final ignored = [visit(10, null, status: OrderStatus.cancelled), visit(11, null, status: OrderStatus.declined)];
    expect(busyIntervals(ignored, 540, 960).known, isTrue);
    expect(busyIntervals([...ignored, visit(12, null)], 540, 960).known, isFalse);
  });
}
