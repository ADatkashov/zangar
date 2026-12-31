import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/ui/job_screen.dart';

import 'support/fake_jobs.dart';
import 'workspace_test.dart' show pumpScreen;

void main() {
  final now = CityTime.now();
  DateTime at(int days) => DateTime(now.year, now.month, now.day + days, 14);

  testWidgets('an accepted job of another day says which day', (t) async {
    final accepted = job(JobStatus.accepted, slot: at(5));
    final api = FakeApi([accepted]);
    await pumpScreen(t, api, JobScreen(job: accepted, api: api));
    expect(find.byKey(const Key('job-date')), findsOneWidget);
  });

  testWidgets('today needs no date, and a whitespace note draws nothing', (t) async {
    final accepted = job(JobStatus.accepted, slot: at(0), note: '  ');
    final api = FakeApi([accepted]);
    await pumpScreen(t, api, JobScreen(job: accepted, api: api));
    expect(find.byKey(const Key('job-date')), findsNothing);
    expect(find.byKey(const Key('job-note')), findsNothing);
  });

  testWidgets('a new assignment can call the client before accepting', (t) async {
    final assigned = job(JobStatus.assigned, slot: at(0), customerName: 'Алия Н.');
    final api = FakeApi([assigned]);
    await pumpScreen(t, api, JobScreen(job: assigned, api: api));
    expect(find.byKey(const Key('job-call')), findsOneWidget);
  });
}
