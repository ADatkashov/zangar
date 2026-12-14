import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_business/orders/team_stats.dart';

import 'orders_api_test.dart' show api, json;

void main() {
  test('partner week starts Monday across New Year, independent of device zone', () {
    final day = businessToday(DateTime.utc(2026, 12, 31, 19));
    final week = TeamRange.preset(TeamPeriod.week, day);
    expect(dateKey(day), '2027-01-01');
    expect(dateKey(week.from), '2026-12-28');
    expect(dateKey(week.to), '2027-01-03');
    expect(TeamRange.preset(TeamPeriod.month, DateTime.utc(2024, 2)).days, 29);
  });

  test('date bounds are inclusive and enforce the server maximum', () {
    final day = DateTime.utc(2026);
    expect(TeamRange(day, DateTime.utc(2027)).days, 366);
    expect(() => TeamRange(day, DateTime.utc(2027, 1, 2)), throwsArgumentError);
    expect(() => TeamRange(day, DateTime.utc(2025)), throwsArgumentError);
  });

  test('authenticated aggregate request, nullable ratings and final partial week', () async {
    final range = TeamRange(DateTime.utc(2026, 12), DateTime.utc(2027, 1));
    final client = api((r) async {
      expect(r.method, 'GET');
      expect(r.url.path, '/api/v1/partner/team-stats');
      expect(r.url.queryParameters, {'from': '2026-12-01', 'to': '2027-01-01'});
      return json({
        'activeEmployees': 0, 'completedOrders': 32, 'revenueTenge': -500,
        'ratingAvg': null, 'dailyCompleted': List.filled(32, 1),
        'employees': [{'id': 's1', 'completed': 32, 'rating': null, 'published': 0}],
        'busy': 0, 'free': 0, 'inactive': 1,
      });
    });
    final data = await client.teamStats(range);
    expect(data.employees.single.rating, isNull);
    expect(data.workload, isNull);
    expect(data.revenueTenge, -500);
    final buckets = data.buckets(range);
    expect(buckets.map((b) => b.count), [7, 7, 7, 7, 4]);
    expect(buckets.last.end, range.to);
  });

  test('missing dates cannot be silently presented as zero', () {
    final day = DateTime.utc(2026);
    expect(() => TeamStats.fromJson({'dailyCompleted': []}, TeamRange(day, day)),
        throwsFormatException);
  });
}
