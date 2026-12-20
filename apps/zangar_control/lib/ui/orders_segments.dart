import '../orders/orders_api.dart';

/// Monitoring segments (ref 164): (id, label key). Counts and filtering are computed
/// client-side over the fetched list — the server list is capped, so every count is
/// an honest lower bound at the cap, never a fabricated total.
const orderSegments = <(String, String)>[
  ('all', 'ordSegAll'),
  ('active', 'ordSegActive'),
  ('scheduled', 'ordSegScheduled'),
  ('completed', 'ordSegCompleted'),
  ('problems', 'ordSegProblems'),
];

const ordersInWork = {'accepted', 'en_route', 'arrived', 'in_progress'};
const ordersScheduled = {'pending', 'confirmed', 'assigned'};

bool orderInSegment(String segment, ControlOrder o, Set<String> problemIds) =>
    switch (segment) {
      'active' => ordersInWork.contains(o.status),
      'scheduled' => ordersScheduled.contains(o.status),
      'completed' => o.status == 'completed',
      'problems' => problemIds.contains(o.id),
      _ => true,
    };

bool orderMatchesQuery(ControlOrder o, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  final hay =
      '${o.orderNumber} ${o.serviceTitle} ${o.partnerName} ${o.specialistName ?? ''} ${o.address}'
          .toLowerCase();
  return hay.contains(q);
}

int orderSegmentCount(
  String segment,
  List<ControlOrder> all,
  Set<String> problemIds,
) => switch (segment) {
  'active' => all.where((o) => ordersInWork.contains(o.status)).length,
  'scheduled' => all.where((o) => ordersScheduled.contains(o.status)).length,
  'completed' => all.where((o) => o.status == 'completed').length,
  'problems' => problemIds.length,
  _ => all.length,
};

bool _completedOn(ControlOrder o, DateTime day) =>
    o.status == 'completed' &&
    o.createdAt.year == day.year &&
    o.createdAt.month == day.month &&
    o.createdAt.day == day.day;

/// Completed orders created today and the signed percentage change against
/// yesterday; the change stays null until yesterday has at least one.
({int today, String? delta}) ordersDoneToday(
  List<ControlOrder> all,
  DateTime now,
) {
  final today = all.where((o) => _completedOn(o, now)).length;
  final yesterday = now.subtract(const Duration(days: 1));
  final before = all.where((o) => _completedOn(o, yesterday)).length;
  final delta = before > 0
      ? '${today >= before ? '+' : ''}${((today - before) / before * 100).round()}%'
      : null;
  return (today: today, delta: delta);
}
