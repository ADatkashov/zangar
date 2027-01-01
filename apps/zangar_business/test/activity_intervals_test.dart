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
}
