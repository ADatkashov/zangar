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
