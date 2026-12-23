import 'dart:async';

import 'package:zangar_design/zangar_design.dart' show Feed;
import 'package:zangar_pro/jobs/models.dart';

import 'fake_jobs.dart';

/// FakeApi whose read endpoints can be held (`gates`) or failed (`fail`) per endpoint name, so
/// state-coverage tests can drive loading / error / offline / retry without touching the real fakes.
class ScriptedApi extends FakeApi {
  ScriptedApi([super.jobs = const []]);

  final fail = <String, Object>{};
  final gates = <String, Completer<void>>{};
  final hits = <String, int>{};

  Object? actError;

  @override
  Future<Object> act(String id, JobAction action, {String? declineReason, String? declineComment}) async {
    if (actError != null) throw actError!;
    return super.act(id, action, declineReason: declineReason, declineComment: declineComment);
  }

  static const server = JobsApiException(500, 'internal_error');
  static const offline = JobsApiException(0, 'offline');

  Future<void> _gate(String name) async {
    hits[name] = (hits[name] ?? 0) + 1;
    final g = gates[name];
    if (g != null) await g.future;
    final e = fail[name];
    if (e != null) throw e;
  }

  @override
  Future<List<Job>> list() async {
    await _gate('list');
    return jobs;
  }

  @override
  Future<ProMe> me() async {
    await _gate('me');
    return super.me();
  }

  @override
  Future<Feed> notifications() async {
    await _gate('notifications');
    return feedData;
  }

  @override
  Future<List<ProReview>> reviews() async {
    await _gate('reviews');
    return super.reviews();
  }

  @override
  Future<List<ProDispute>> disputes() async {
    await _gate('disputes');
    return super.disputes();
  }

  @override
  Future<List<SupportReq>> supportRequests() async {
    await _gate('support');
    return super.supportRequests();
  }

  @override
  Future<List<ThreadMsg>> supportMessages(String id) async {
    await _gate('supportMessages');
    return super.supportMessages(id);
  }

  @override
  Future<List<ProScheduleDay>> companySchedule() async {
    await _gate('companySchedule');
    return super.companySchedule();
  }

  @override
  Future<List<JobPhoto>> photos(String jobId) async {
    await _gate('photos');
    return super.photos(jobId);
  }

  @override
  Future<List<Estimate>> estimates(String jobId) async {
    await _gate('estimates');
    return super.estimates(jobId);
  }
}
