/// Calendar days in the partner API use Almaty dates, not device-local instants.
DateTime businessToday(DateTime now) {
  final local = now.toUtc().add(const Duration(hours: 5));
  return DateTime.utc(local.year, local.month, local.day);
}

String dateKey(DateTime day) => day.toIso8601String().split('T').first;

enum TeamPeriod { today, week, month, custom }

class TeamRange {
  TeamRange(DateTime start, DateTime end)
      : from = DateTime.utc(start.year, start.month, start.day),
        to = DateTime.utc(end.year, end.month, end.day) {
    if (days < 1 || days > 366) throw ArgumentError('Expected 1–366 days');
  }

  factory TeamRange.preset(TeamPeriod period, DateTime today) {
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return switch (period) {
      TeamPeriod.today => TeamRange(today, today),
      TeamPeriod.week => TeamRange(monday, monday.add(const Duration(days: 6))),
      TeamPeriod.month => TeamRange(
        DateTime.utc(today.year, today.month),
        DateTime.utc(today.year, today.month + 1, 0),
      ),
      TeamPeriod.custom => throw ArgumentError('Custom range requires dates'),
    };
  }

  final DateTime from, to;
  int get days => to.difference(from).inDays + 1;
}

typedef EmployeeTotals = ({String id, int completed, double? rating, int published});
typedef CompletionBucket = ({DateTime start, DateTime end, int count});

class TeamStats {
  const TeamStats({
    required this.activeEmployees, required this.completedOrders,
    required this.revenueTenge, required this.ratingAvg,
    required this.dailyCompleted, required this.employees,
    required this.busy, required this.free, required this.inactive,
  });

  factory TeamStats.fromJson(Map<String, dynamic> json, TeamRange range) {
    final daily = (json['dailyCompleted'] as List).cast<int>();
    if (daily.length != range.days || daily.any((n) => n < 0)) {
      throw const FormatException('Invalid daily completion series');
    }
    return TeamStats(
      activeEmployees: json['activeEmployees'] as int,
      completedOrders: json['completedOrders'] as int,
      revenueTenge: json['revenueTenge'] as int,
      ratingAvg: (json['ratingAvg'] as num?)?.toDouble(),
      dailyCompleted: daily,
      employees: [
        for (final employee in (json['employees'] as List).cast<Map<String, dynamic>>())
          (id: employee['id'] as String,
           completed: employee['completed'] as int,
           rating: (employee['rating'] as num?)?.toDouble(),
           published: employee['published'] as int),
      ],
      busy: json['busy'] as int,
      free: json['free'] as int,
      inactive: json['inactive'] as int,
    );
  }

  final int activeEmployees, completedOrders, revenueTenge, busy, free, inactive;
  final double? ratingAvg;
  final List<int> dailyCompleted;
  final List<EmployeeTotals> employees;
  double? get workload => busy + free == 0 ? null : busy / (busy + free);

  List<CompletionBucket> buckets(TeamRange range) {
    final size = range.days > 31 ? 7 : 1;
    final result = <CompletionBucket>[];
    for (var i = 0; i < range.days; i += size) {
      final end = (i + size).clamp(0, range.days);
      result.add((
        start: range.from.add(Duration(days: i)),
        end: range.from.add(Duration(days: end - 1)),
        count: dailyCompleted.sublist(i, end).reduce((a, b) => a + b),
      ));
    }
    return result;
  }
}
