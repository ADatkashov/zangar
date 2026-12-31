import '../jobs/models.dart';

/// What the home tab derives from the loaded jobs: today's counters, the new orders awaiting
/// acceptance and the next open job. Pure, so it is testable without a widget tree.
class DashboardDay {
  DashboardDay._({
    required this.assignedToday,
    required this.inWorkToday,
    required this.doneToday,
    required this.fresh,
    required this.next,
  });

  factory DashboardDay.from(List<Job> jobs, DateTime now) {
    bool sameDay(DateTime a) =>
        a.year == now.year && a.month == now.month && a.day == now.day;
    final today = jobs.where((j) => sameDay(j.slot)).toList();
    final assignedToday = today
        .where((j) => j.status == JobStatus.assigned)
        .length;
    final inWorkToday = today
        .where(
          (j) =>
              j.status == JobStatus.accepted ||
              j.status == JobStatus.enRoute ||
              j.status == JobStatus.arrived ||
              j.status == JobStatus.inProgress,
        )
        .length;
    final doneToday = today
        .where((j) => j.status == JobStatus.completed)
        .length;
    final fresh = jobs.where((j) => j.status == JobStatus.assigned).toList()
      ..sort((a, b) => a.slot.compareTo(b.slot));
    final next =
        jobs
            .where(
              (j) =>
                  j.status != JobStatus.completed &&
                  j.status != JobStatus.cancelled,
            )
            .toList()
          ..sort((a, b) => a.slot.compareTo(b.slot));
    return DashboardDay._(
      assignedToday: assignedToday,
      inWorkToday: inWorkToday,
      doneToday: doneToday,
      fresh: fresh,
      next: next,
    );
  }

  final int assignedToday;
  final int inWorkToday;
  final int doneToday;

  /// Assigned (not yet accepted) jobs, soonest first.
  final List<Job> fresh;

  /// Jobs that are neither completed nor cancelled, soonest first.
  final List<Job> next;
}

/// What the Today screen is about: the job in progress, or a new assignment awaiting the answer, and what follows.
class TodayFocus {
  const TodayFocus._(this.current, this.fresh, this.later);

  factory TodayFocus.from(DashboardDay day, DateTime now) {
    const onTheWay = [JobStatus.inProgress, JobStatus.arrived, JobStatus.enRoute];
    Job? current;
    for (final status in onTheWay) {
      current ??= day.next.where((j) => j.status == status).firstOrNull;
    }
    var fresh = current == null ? day.fresh.firstOrNull : null;
    // An accepted job of a later day is not «now»: it gets no action until its day. Today's goes before a leftover.
    final today = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day + 1);
    final due = day.next.where((j) => j.status == JobStatus.accepted && j.slot.isBefore(endOfToday));
    final accepted = due.where((j) => !j.slot.isBefore(today)).firstOrNull ?? due.firstOrNull;
    // An assignment for a later day does not hide the job of today: it waits first in «what follows».
    final forToday = accepted != null && !accepted.slot.isBefore(today);
    final waiting = fresh != null && forToday && !fresh.slot.isBefore(endOfToday) ? fresh : null;
    if (waiting != null) fresh = null;
    if (fresh == null) current ??= accepted;
    final rest = day.next.where((j) => j.id != current?.id && j.id != fresh?.id && j.id != waiting?.id);
    final later = [?waiting, ...rest].take(2).toList();
    return TodayFocus._(current, fresh, later);
  }

  final Job? current;
  final Job? fresh;
  final List<Job> later;
}
