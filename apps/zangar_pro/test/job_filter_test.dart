import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_pro/jobs/job_filter.dart';
import 'package:zangar_pro/jobs/models.dart';

void main() {
  final jobs = [
    for (final status in JobStatus.values)
      Job(
        id: status.name,
        status: status,
        serviceTitle: 'Repair',
        slot: DateTime(2026, 1, 20, 14 - status.index),
        street: 'Abay',
        apartment: '5',
        version: 1,
      ),
  ];

  test('each status belongs to exactly one segment besides all', () {
    for (final job in jobs) {
      expect(JobSegment.all.includes(job.status), isTrue);
      expect(JobSegment.values.skip(1).where((s) => s.includes(job.status)), hasLength(1));
    }
    for (final segment in [JobSegment.fresh, JobSegment.active]) {
      final filtered = JobFilter(status: segment.name).select(jobs, JobSegment.all);
      expect(filtered, const JobFilter().select(jobs, segment));
    }
  });

  test('history defaults to completed before cancelled unless sorted by time', () {
    expect(const JobFilter().select(jobs, JobSegment.history).map((j) => j.status), [JobStatus.completed, JobStatus.cancelled]);
    expect(const JobFilter(query: ' ABAY ', sort: 'time').select(jobs, JobSegment.history).map((j) => j.status), [
      JobStatus.cancelled,
      JobStatus.completed,
    ]);
    expect(const JobFilter(status: 'done').select(jobs, JobSegment.active), isEmpty);
  });
}
