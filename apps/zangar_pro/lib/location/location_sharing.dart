import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/models.dart';
import 'position.dart';

/// What the specialist is told about sharing.
enum SharingIssue { serviceOff, denied, deniedForever, noFix, offline, failed, refused, removalPending }

/// Strictly opt-in sharing of the specialist's position for one order on the way to it. Nothing is read or sent
/// until [start]; the choice is never stored. It ends on [stop], when the order leaves `en_route` or is no longer
/// this specialist's, and on sign-out. While the app is in the background nothing is read or sent.
class LocationSharing extends ChangeNotifier {
  LocationSharing({
    required this.api,
    required this.source,
    required this.jobs,
    RealtimeClient? realtime,
    this.interval = const Duration(seconds: 15),
    this.signOutTimeout = const Duration(seconds: 5),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    _subscription = realtime?.subscribe(
      topics: const {RealtimeTopics.order},
      bookingId: () => _jobId,
      onRefresh: verify,
    );
  }

  final LocationSharingApi api;
  final PositionSource source;

  /// The specialist's jobs as the server has them now.
  final Future<List<Job>> Function() jobs;
  final Duration interval;
  final Duration signOutTimeout;
  final DateTime Function() _now;

  RealtimeSubscription? _subscription;
  Timer? _timer;
  String? _jobId;

  /// An order whose last point still has to be deleted: the DELETE did not get through.
  String? _removal;
  Future<void>? _sending;
  SharingIssue? _issue;
  DateTime? _sentAt;
  bool _paused = false;
  bool _disposed = false;

  /// Bumped whenever sharing ends, so that a fix or an answer of an earlier trip is ignored.
  int _generation = 0;
  int? _ticking;

  /// Bumped by [halt]: an answer that arrives after sign-out must not bring anything back.
  int _session = 0;

  /// The order being shared, null while sharing is off.
  String? get jobId => _jobId;
  SharingIssue? get issue => _issue;

  /// When the server last accepted a point of this trip.
  DateTime? get sentAt => _sentAt;

  /// The specialist's explicit opt-in for [job].
  Future<void> start(Job job) async {
    if (job.status != JobStatus.enRoute || _jobId == job.id) return;
    if (_jobId != null) await stop();
    _generation++;
    _jobId = job.id;
    if (_removal == job.id) _removal = null;
    _issue = null;
    _sentAt = null;
    _changed();
    _schedule();
    await _tick();
  }

  /// Switches sharing off and deletes the point. [because] says why when it was not the specialist's choice.
  Future<void> stop({SharingIssue? because}) async {
    final id = _jobId;
    if (id == null) return;
    _reset();
    _issue = because;
    _changed();
    await _remove(id);
  }

  /// The server's newer view of [job], from a screen that has just read it.
  Future<void> observe(Job job) async {
    if (job.id == _jobId && job.status != JobStatus.enRoute) await stop();
  }

  /// Re-reads the shared order: stops when it is over, cancelled or given to somebody else.
  Future<void> verify() async {
    final id = _jobId;
    if (id == null) return;
    final List<Job> list;
    try {
      list = await jobs();
    } catch (_) {
      return; // unknown: the next send gets the server's answer
    }
    if (id != _jobId) return;
    if (!list.any((j) => j.id == id && j.status == JobStatus.enRoute)) await stop();
  }

  void pause() {
    _paused = true;
    _timer?.cancel();
    _timer = null;
  }

  void resume() {
    if (!_paused) return;
    _paused = false;
    _schedule();
    if (_jobId != null || _removal != null) unawaited(verify().then((_) => _onTimer()));
  }

  /// Before the tokens are wiped: deletes what is on the server, without holding up sign-out.
  Future<void> shutdown() async {
    final ids = {?_jobId, ?_removal};
    final sending = _sending;
    halt();
    try {
      await _removeAll(ids, sending).timeout(signOutTimeout);
    } catch (_) {
      // Sign-out must always complete; the server drops the point when the trip ends.
    }
  }

  Future<void> _removeAll(Set<String> ids, Future<void>? sending) async {
    try {
      await sending;
    } catch (_) {
      // the point may still be there: delete it anyway
    }
    for (final id in ids) {
      await api.remove(id);
    }
  }

  /// The session is over: forget everything, no network. [notify] is false while the tree is being torn down.
  void halt({bool notify = true}) {
    _session++;
    final changed = _jobId != null || _removal != null || _issue != null;
    _reset();
    _removal = null;
    _issue = null;
    _timer?.cancel();
    _timer = null;
    if (changed && notify) _changed();
  }

  @override
  void dispose() {
    halt(notify: false);
    _subscription?.cancel();
    _disposed = true;
    super.dispose();
  }

  void _reset() {
    _generation++;
    _jobId = null;
    _sentAt = null;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// One timer, only while there is something to do.
  void _schedule() {
    final needed = !_paused && !_disposed && (_jobId != null || _removal != null);
    if (!needed) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(interval, (_) => _onTimer());
    }
  }

  void _onTimer() {
    if (_paused) return;
    final removal = _removal;
    if (removal != null) unawaited(_remove(removal));
    unawaited(_tick());
  }

  Future<void> _remove(String id) async {
    final session = _session;
    // A point still on its way must not land after the DELETE.
    try {
      await _sending;
    } catch (_) {
      // its failure is already handled by the sender
    }
    if (session != _session || _jobId == id) return;
    var removed = true;
    try {
      await api.remove(id);
    } on JobsApiException catch (e) {
      removed = e.notFound;
    } catch (_) {
      removed = false;
    }
    if (session != _session || _jobId == id) return;
    if (removed) {
      if (_removal == id) _removal = null;
      if (_issue == SharingIssue.removalPending) _issue = null;
    } else {
      _removal = id;
      _issue = SharingIssue.removalPending;
    }
    _changed();
    _schedule();
  }

  Future<void> _tick() async {
    final id = _jobId;
    final generation = _generation;
    if (id == null || _paused || _ticking == generation) return;
    _ticking = generation;
    try {
      final reading = await source.read();
      if (generation != _generation || _paused) return;
      final position = reading.position;
      if (position == null) {
        await _unavailable(reading.problem!);
        return;
      }
      final sending = api.share(id, position);
      _sending = sending;
      await sending;
      if (generation != _generation) return;
      _sentAt = _now();
      _issue = null;
      _changed();
    } on JobsApiException catch (e) {
      if (generation != _generation) return;
      // 404: not this specialist's order any more; 409 not_en_route: the trip is over.
      if (e.notFound || e.status == 409) {
        await stop();
      } else if (e.status == 403) {
        await stop(because: SharingIssue.refused); // deactivated or restricted: retrying will not help
      } else {
        _fail(e.offline ? SharingIssue.offline : SharingIssue.failed);
      }
    } catch (_) {
      if (generation == _generation) _fail(SharingIssue.offline);
    } finally {
      if (_ticking == generation) _ticking = null;
    }
  }

  Future<void> _unavailable(PositionProblem problem) async {
    switch (problem) {
      // Without permission there is nothing to share: switch off instead of asking again every few seconds.
      case PositionProblem.denied:
        await stop(because: SharingIssue.denied);
      case PositionProblem.deniedForever:
        await stop(because: SharingIssue.deniedForever);
      case PositionProblem.serviceOff:
        _fail(SharingIssue.serviceOff);
      case PositionProblem.noFix:
        _fail(SharingIssue.noFix);
    }
  }

  void _fail(SharingIssue issue) {
    _issue = issue;
    _changed();
  }
}
