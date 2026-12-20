import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_control/orders/orders_api.dart';
import 'package:zangar_control/ui/orders_segments.dart';

ControlOrder _order(
  String id,
  String status,
  DateTime createdAt, {
  String title = 'Электрик',
  String? specialist,
}) => ControlOrder(
  id: id,
  status: status,
  serviceTitle: title,
  partnerName: 'Мастер ТОО',
  specialistName: specialist,
  slot: DateTime(2026, 12, 8, 10),
  street: 'Абая 10',
  apartment: '25',
  createdAt: createdAt,
);

void main() {
  final now = DateTime(2026, 12, 8, 15);
  final all = [
    _order('a', 'pending', now),
    _order('b', 'in_progress', now),
    _order('c', 'completed', now),
    _order('d', 'completed', now.subtract(const Duration(days: 1))),
    _order('e', 'completed', now.subtract(const Duration(days: 1))),
  ];

  test('segments filter by status and by the problem ids', () {
    expect(all.where((o) => orderInSegment('active', o, {})).map((o) => o.id), [
      'b',
    ]);
    expect(
      all.where((o) => orderInSegment('scheduled', o, {})).map((o) => o.id),
      ['a'],
    );
    expect(all.where((o) => orderInSegment('completed', o, {})).length, 3);
    expect(
      all.where((o) => orderInSegment('problems', o, {'e'})).map((o) => o.id),
      ['e'],
    );
    expect(all.where((o) => orderInSegment('all', o, {})).length, 5);
  });

  test('segment counts are lower bounds over the fetched list', () {
    expect(orderSegmentCount('all', all, {}), 5);
    expect(orderSegmentCount('active', all, {}), 1);
    expect(orderSegmentCount('scheduled', all, {}), 1);
    expect(orderSegmentCount('completed', all, {}), 3);
    expect(orderSegmentCount('problems', all, {'a', 'b'}), 2);
  });

  test('search matches number, service, company, specialist and address, ignoring case and spaces', () {
    final o = _order('x', 'pending', now, specialist: 'Ерлан');
    expect(orderMatchesQuery(o, ''), isTrue);
    expect(orderMatchesQuery(o, '  элЕКТ '), isTrue);
    expect(orderMatchesQuery(o, 'ерлан'), isTrue);
    expect(orderMatchesQuery(o, 'абая'), isTrue);
    expect(orderMatchesQuery(o, 'сантехник'), isFalse);
  });

  test('done today compares with yesterday and stays empty without a base', () {
    final stats = ordersDoneToday(all, now);
    expect(stats.today, 1);
    expect(stats.delta, '-50%');
    final noBase = ordersDoneToday([_order('c', 'completed', now)], now);
    expect(noBase.today, 1);
    expect(noBase.delta, isNull);
    expect(
      ordersDoneToday([
        _order('c', 'completed', now),
        ...all.skip(3),
      ], now).delta,
      '-50%',
    );
    expect(
      ordersDoneToday([..._two(now), ...all.skip(3).take(1)], now).delta,
      '+100%',
    );
  });
}

List<ControlOrder> _two(DateTime now) => [
  _order('p', 'completed', now),
  _order('q', 'completed', now),
];
