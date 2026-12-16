import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/shell/overview_stats.dart';

ControlOrder _o(String id, String status, DateTime createdAt, DateTime slot) => ControlOrder(
      id: id,
      status: status,
      serviceTitle: 'Service $id',
      partnerName: 'Partner',
      specialistName: null,
      slot: slot,
      street: 'Street 1',
      apartment: '1',
      createdAt: createdAt,
    );

void main() {
  final now = DateTime(2026, 12, 15, 12);
  final orders = [
    _o('a', 'pending', DateTime(2026, 12, 15, 9), DateTime(2026, 12, 16, 10)),
    _o('b', 'completed', DateTime(2026, 12, 14, 9), DateTime(2026, 12, 14, 10)),
    _o('c', 'pending', DateTime(2026, 12, 1, 9), DateTime(2026, 12, 2, 10)),
    _o('d', 'cancelled', DateTime(2026, 11, 20, 9), DateTime(2026, 11, 20, 10)),
  ];

  test('Dashboard periods end on the selected Almaty day across year boundaries', () {
    final midnight = almatyWallNow(DateTime.utc(2026, 12, 31, 19));
    expect(midnight, DateTime(2027, 1, 1));
    expect(dashboardDates(midnight, 7, 0), (start: DateTime(2026, 12, 26), end: midnight));
    expect(dashboardDates(midnight, 30, 0).start, DateTime(2026, 12, 3));
    expect(dashboardDates(midnight, 1, 1).end, DateTime(2026, 12, 31));
  });

  test('chart and status breakdown match selected order count including idle days', () {
    for (final (days, ago) in [(1, 0), (1, 1), (7, 0), (30, 0)]) {
      final series = dashboardSeries(orders, days, ago, now);
      final total = periodCounts(orders, days, ago, now).current;
      expect(series.buckets.length, days == 1 ? 24 : days);
      expect(series.buckets.reduce((a,b) => a+b), total);
      expect(series.orders.length, total);
    }
    expect(dashboardSeries(orders, 1, 1, now).orders.single.id, 'b');
    expect(dashboardSeries(orders, 1, 0, now).buckets[9], 1);
    expect(dashboardSeries(orders, 7, 0, now).buckets, [0, 0, 0, 0, 0, 1, 1]);
    expect(dashboardSeries(orders, 7, 0, DateTime(2027, 1, 1)).orders, isEmpty);
  });

  test('period filter keeps the inclusive window', () {
    expect(ordersInPeriod(orders, 1, now).map((o) => o.id), ['a']);
    expect(ordersInPeriod(orders, 7, now).map((o) => o.id), ['a', 'b']);
    expect(ordersInPeriod(orders, 30, now).map((o) => o.id), ['a', 'b', 'c', 'd']);
  });

  test('period counts split current vs previous equal windows', () {
    // today (15.12) vs yesterday; week ending today vs the week before.
    expect(periodCounts(orders, 1, 0, now), (current: 1, previous: 1));
    expect(periodCounts(orders, 1, 1, now), (current: 1, previous: 0));
    expect(periodCounts(orders, 7, 0, now), (current: 2, previous: 0));
    expect(periodCounts(orders, 30, 0, now), (current: 4, previous: 0));
  });

  test('status counts only present statuses', () {
    expect(statusCounts(orders), {'pending': 2, 'completed': 1, 'cancelled': 1});
    expect(statusCounts(const []), isEmpty);
  });

  test('daily counts anchor to the latest order day', () {
    final days = dailyCounts(orders, 14, now);
    expect(days.length, 14);
    expect(days.last, 1); // 2026-12-15: order a
    expect(days[days.length - 2], 1); // 2026-12-14: order b
    expect(days.fold<int>(0, (a, b) => a + b), 2); // c (12-01) and d fall outside the 14-day window (from 12-02)
    expect(dailyCounts(const [], 14, now), List.filled(14, 0));
  });

  test('problem orders are non-terminal with a passed slot', () {
    expect(problemOrders(orders, now).map((o) => o.id), ['c']);
  });

  test('latest orders sort by creation desc and respect the limit', () {
    expect(latestOrders(orders, 2).map((o) => o.id), ['a', 'b']);
    expect(latestOrders(orders, 10).length, 4);
  });
}
