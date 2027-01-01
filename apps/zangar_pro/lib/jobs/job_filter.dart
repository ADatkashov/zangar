import 'models.dart';
import 'package:zangar_design/zangar_design.dart';

enum JobSegment {
  all,
  fresh,
  active,
  history;

  bool includes(JobStatus status) => switch (this) {
    all => true,
    fresh => status == JobStatus.assigned,
    active =>
      status == JobStatus.accepted ||
          status == JobStatus.enRoute ||
          status == JobStatus.arrived ||
          status == JobStatus.inProgress,
    history => status == JobStatus.completed || status == JobStatus.cancelled,
  };
}

class JobFilter {
  const JobFilter({this.query = '', this.period = 'all', this.status = 'all', this.sort = 'default'});
  final String query;
  final String period; // all | today | tomorrow | week
  final String status; // all | fresh | active | done | cancelled (ref 20 chips)
  final String sort; // default (by status: open first) | time (nearest slot first)
  bool get isActive => query.trim().isNotEmpty || period != 'all' || status != 'all' || sort != 'default';

  bool matches(Job j) {
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty && !'${j.orderNumber ?? ''} ${j.serviceTitle} ${j.address}'.toLowerCase().contains(q)) {
      return false;
    }
    final statusOk = switch (status) {
      'fresh' => JobSegment.fresh.includes(j.status),
      'active' => JobSegment.active.includes(j.status),
      'done' => j.status == JobStatus.completed,
      'cancelled' => j.status == JobStatus.cancelled,
      _ => true,
    };
    if (!statusOk) return false;
    final now = CityTime.now();
    bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    return switch (period) {
      'today' => sameDay(j.slot, now),
      'tomorrow' => sameDay(j.slot, now.add(const Duration(days: 1))),
      'week' =>
        !j.slot.isBefore(DateTime(now.year, now.month, now.day)) &&
            j.slot.isBefore(DateTime(now.year, now.month, now.day).add(const Duration(days: 7))),
      _ => true,
    };
  }

  List<Job> select(List<Job> source, JobSegment segment) {
    return source.where((j) => segment.includes(j.status) && matches(j)).toList()..sort((a, b) {
      if (sort == 'time') return a.slot.compareTo(b.slot);
      int rank(JobStatus st) => st == JobStatus.completed
          ? 1
          : st == JobStatus.cancelled
          ? 2
          : 0;
      final ra = rank(a.status), rb = rank(b.status);
      if (ra != rb) return ra - rb;
      return ra == 0 ? a.slot.compareTo(b.slot) : b.slot.compareTo(a.slot); // history: newest first
    });
  }
}
