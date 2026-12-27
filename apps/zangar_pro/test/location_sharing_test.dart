import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zangar_pro/jobs/models.dart';
import 'package:zangar_pro/location/location_sharing.dart';
import 'package:zangar_pro/location/position.dart';

import 'support/fake_jobs.dart' show job;
import 'support/fake_realtime.dart';
import 'support/fake_sharing.dart';

const _tick = Duration(seconds: 15);

void main() {
  late FakePositions positions;
  late FakeLocationApi api;
  late List<Job> server;
  final trip = job(JobStatus.enRoute);

  LocationSharing sharing() {
    final s = LocationSharing(api: api, source: positions, jobs: () async => server);
    addTearDown(s.dispose);
    return s;
  }

  setUp(() {
    positions = FakePositions();
    api = FakeLocationApi();
    server = [trip];
  });

  // testWidgets runs on a fake clock and fails on any timer left running: that is the leak check.

  testWidgets('nothing is read or sent before the opt-in, or outside en route', (t) async {
    final s = sharing();
    await t.pump(_tick * 2);
    await s.start(job(JobStatus.accepted));
    await t.pump(_tick);
    expect(s.jobId, isNull);
    expect(positions.reads, 0);
    expect(api.log, isEmpty);
  });

  testWidgets('sends at once and every 15 s; switching off deletes and stops the timer', (t) async {
    final s = sharing();
    await s.start(trip);
    expect(api.log, ['put:j1']);
    expect(s.sentAt, isNotNull);
    await t.pump(_tick);
    await t.pump(_tick);
    expect(api.log, ['put:j1', 'put:j1', 'put:j1']);
    await s.stop();
    await t.pump(_tick * 3);
    expect(api.log.skip(3), ['delete:j1']);
    expect(s.jobId, isNull);
    expect(s.issue, isNull);
  });

  testWidgets('stops when a screen sees the job leave en route', (t) async {
    final s = sharing();
    await s.start(trip);
    await s.observe(job(JobStatus.enRoute, id: 'other'));
    expect(s.jobId, 'j1');
    await s.observe(job(JobStatus.arrived));
    await t.pump(_tick);
    expect(api.log, ['put:j1', 'delete:j1']);
  });

  for (final (name, error) in [
    ('reassigned (404)', const JobsApiException(404, 'job_not_found')),
    ('no longer en route (409)', const JobsApiException(409, 'not_en_route')),
  ]) {
    testWidgets('stops when the server says the job is $name', (t) async {
      final s = sharing();
      await s.start(trip);
      api.shareError = error;
      await t.pump(_tick);
      await t.pump(_tick);
      expect(s.jobId, isNull);
      expect(api.log, ['put:j1', 'delete:j1']);
    });
  }

  testWidgets('stops when the account is refused (403)', (t) async {
    final s = sharing();
    api.shareError = const JobsApiException(403, 'specialist_deactivated');
    await s.start(trip);
    await t.pump(_tick);
    expect(s.jobId, isNull);
    expect(s.issue, SharingIssue.refused);
  });

  testWidgets('an order signal re-reads the job and stops when it was given to somebody else', (t) async {
    final (client, sockets) = fakeRealtime();
    addTearDown(client.dispose);
    client.start();
    await t.pump();
    sockets.single.ready();
    final s = LocationSharing(api: api, source: positions, jobs: () async => server, realtime: client);
    addTearDown(s.dispose);
    await s.start(trip);
    await t.pump(const Duration(seconds: 1)); // the resync of the fresh connection
    server = [];
    sockets.single.signal('order', booking: 'another');
    await t.pump(const Duration(seconds: 1));
    expect(s.jobId, 'j1', reason: 'another order is not this trip');
    sockets.single.signal('order', booking: 'j1');
    await t.pump(const Duration(seconds: 1));
    expect(s.jobId, isNull);
    expect(api.log, ['put:j1', 'delete:j1']);
    client.stop();
  });

  testWidgets('sign-out deletes the point; a slow server does not hold it up', (t) async {
    final s = sharing();
    await s.start(trip);
    await s.shutdown();
    await t.pump(_tick * 2);
    expect(api.log, ['put:j1', 'delete:j1']);
    expect(s.jobId, isNull);

    await s.start(trip);
    api.shareGate = Completer<void>();
    await t.pump(_tick);
    var done = false;
    unawaited(s.shutdown().then((_) => done = true));
    await t.pump(const Duration(seconds: 6));
    expect(done, isTrue);
    expect(s.jobId, isNull);
    api.shareGate!.complete();
    await t.pump(_tick);
  });

  testWidgets('pauses in the background and sends again on return', (t) async {
    final s = sharing();
    await s.start(trip);
    s.pause();
    await t.pump(_tick * 4);
    expect(positions.reads, 1);
    s.resume();
    await t.pump();
    expect(api.log, ['put:j1', 'put:j1']);
    s.pause();
    server = [job(JobStatus.arrived)];
    s.resume();
    await t.pump();
    expect(s.jobId, isNull);
  });

  testWidgets('without permission sharing stays off and does not ask again', (t) async {
    final s = sharing();
    positions.next = const PositionReading.unavailable(PositionProblem.deniedForever);
    await s.start(trip);
    await t.pump(_tick * 3);
    expect(s.jobId, isNull);
    expect(s.issue, SharingIssue.deniedForever);
    expect(positions.reads, 1);
    expect(api.log, ['delete:j1']);
  });

  testWidgets('no GPS or no network is said honestly and retried', (t) async {
    final s = sharing();
    positions.next = const PositionReading.unavailable(PositionProblem.serviceOff);
    await s.start(trip);
    expect(s.jobId, 'j1');
    expect(s.issue, SharingIssue.serviceOff);
    expect(api.log, isEmpty);
    positions.next = const PositionReading(DevicePosition(43, 76));
    api.shareError = const JobsApiException(0, 'offline');
    await t.pump(_tick);
    expect(s.issue, SharingIssue.offline);
    api.shareError = null;
    await t.pump(_tick);
    expect(s.issue, isNull);
    expect(api.log, ['put:j1']);
    await s.stop();
  });

  testWidgets('a failed delete is admitted and retried until it gets through', (t) async {
    final s = sharing();
    await s.start(trip);
    api.removeError = const JobsApiException(0, 'offline');
    await s.stop();
    expect(s.issue, SharingIssue.removalPending);
    await t.pump(_tick);
    expect(api.log, ['put:j1']);
    api.removeError = null;
    await t.pump(_tick);
    expect(api.log, ['put:j1', 'delete:j1']);
    expect(s.issue, isNull);
    await t.pump(_tick * 2);
    expect(api.log, ['put:j1', 'delete:j1']);
  });

  testWidgets('a point in flight never lands after the delete', (t) async {
    final s = sharing();
    api.shareGate = Completer<void>();
    unawaited(s.start(trip));
    await t.pump();
    unawaited(s.stop());
    await t.pump();
    expect(api.log, isEmpty);
    api.shareGate!.complete();
    await t.pump();
    expect(api.log, ['put:j1', 'delete:j1']);
  });

  testWidgets('a fix that arrives after switching off is not sent', (t) async {
    final s = sharing();
    positions.gate = Completer<void>();
    unawaited(s.start(trip));
    await t.pump();
    await s.stop();
    positions.gate!.complete();
    await t.pump();
    expect(api.log, ['delete:j1']);
  });
}
