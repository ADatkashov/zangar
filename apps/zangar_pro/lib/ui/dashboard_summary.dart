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
