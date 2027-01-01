import 'dart:async';

import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_pro/jobs/jobs_api.dart';
import 'package:zangar_pro/jobs/models.dart';

Job job(
  JobStatus s, {
  String id = 'j1',
  DateTime? slot,
  DateTime? slotEnd,
  DateTime? startedAt,
  DateTime? acceptedAt,
  DateTime? enRouteAt,
  DateTime? arrivedAt,
  String title = 'Электрик',
  int version = 1,
  String? customerName,
  String note = 'Домофон 25',
  String? cancelReasonCategory,
  String? orderNumber,
}) => Job(
  id: id,
  status: s,
  serviceTitle: title,
  slot: slot ?? DateTime(2026, 12, 8, 10),
  slotEnd: slotEnd,
  startedAt: startedAt,
  acceptedAt: acceptedAt,
  enRouteAt: enRouteAt,
  arrivedAt: arrivedAt,
  street: 'Абая 10',
  apartment: '25',
  note: note,
  version: version,
  customerName: customerName,
  cancelReasonCategory: cancelReasonCategory,
  orderNumber: orderNumber,
);

/// Server stand-in: holds jobs and applies the REAL transition table of the contract; tests can break it to simulate a race.
class FakeApi implements JobsApi, JobPaymentApi, JobProblemPhotoApi, JobStagesApi, OwnHoursApi {
  /// The work report, as the server holds it; the writes below change it.
  WorkReport report = const WorkReport();
  Object? reportError;
  Object? reportWriteError;

  /// `Idempotency-Key` of every stage request, refused ones included.
  final stageKeys = <String>[];

  @override
  Future<WorkReport> workReport(String jobId) async {
    if (reportError != null) throw reportError!;
    return report;
  }

  void _stageWrite(String call) {
    calls.add(call);
    if (reportWriteError != null) throw reportWriteError!;
  }

  @override
  Future<WorkStage> addStage(String jobId, String title, {required String key}) async {
    stageKeys.add(key);
    _stageWrite('stage-add:$jobId:$title');
    final stage = WorkStage(id: 's${report.stages.length + 1}', position: report.stages.length + 1, title: title, status: StageStatus.pending);
    report = WorkReport(stages: [...report.stages, stage], comment: report.comment);
    return stage;
  }

  @override
  Future<WorkStage> advanceStage(String jobId, String stageId, StageStatus to) async {
    _stageWrite('stage:$jobId:$stageId:${to.wire}');
    final old = report.stages.firstWhere((s) => s.id == stageId);
    final stage = WorkStage(id: old.id, position: old.position, title: old.title, status: to);
    report = WorkReport(stages: [for (final s in report.stages) s.id == stageId ? stage : s], comment: report.comment);
    return stage;
  }

  @override
  Future<String> saveMasterComment(String jobId, String comment) async {
    _stageWrite('comment:$jobId:$comment');
    report = WorkReport(stages: report.stages, comment: comment);
    return comment;
  }

  List<String> problemPhotoIds = [];
  Object? problemPhotosError;
  Object? problemUrlError;

  @override
  Future<List<String>> problemPhotos(String jobId) async {
    if (problemPhotosError != null) throw problemPhotosError!;
    return List.of(problemPhotoIds);
  }

  @override
  Future<String> problemPhotoUrl(String jobId, String photoId) async {
    calls.add('problem-url:$photoId');
    if (problemUrlError != null) throw problemUrlError!;
    return 'https://storage.test/problem/$photoId';
  }

  Feed feedData = const Feed(unread: 0, items: []);
  bool feedRead = false;

  @override
  Future<Feed> notifications() async => feedData;

  @override
  Future<void> markNotificationsRead() async => feedRead = true;

  FakeApi(this.jobs);
  List<Job> jobs;
  Object? listError;
  int listCalls = 0;
  final calls = <String>[];
  Completer<void>? gate;
  bool stale = false; // the next action answers 409 and the job is already completed server-side

  static const _next = {
    JobAction.accept: (JobStatus.assigned, JobStatus.accepted),
    JobAction.depart: (JobStatus.accepted, JobStatus.enRoute),
    JobAction.arrive: (JobStatus.enRoute, JobStatus.arrived),
    JobAction.start: (JobStatus.arrived, JobStatus.inProgress),
    JobAction.complete: (JobStatus.inProgress, JobStatus.completed),
  };

  // direct payment: what the server answers, plus failures a test can inject
  OrderPayment paymentData = const OrderPayment();
  Object? paymentError;
  Object? paymentConfirmError;
  int paymentReads = 0;

  @override
  Future<OrderPayment> payment(String jobId) async {
    paymentReads++; // a read, not an action: kept out of [calls]
    if (paymentError != null) throw paymentError!;
    return paymentData;
  }

  @override
  Future<OrderPayment> confirmPayment(
    String jobId, {
    required int amountTenge,
    required PaymentMethod method,
  }) async {
    calls.add('payment-confirm:$jobId:$amountTenge:${method.wire}');
    if (paymentConfirmError != null) throw paymentConfirmError!;
    return paymentData = OrderPayment(
      amountTenge: amountTenge,
      canConfirm: paymentData.canConfirm,
      methods: paymentData.methods,
      payment: Payment(
        status: PaymentStatus.succeeded,
        amountTenge: amountTenge,
        method: method,
        confirmedByRole: 'specialist',
        confirmedAt: DateTime.utc(2026, 12, 14, 11, 5),
      ),
    );
  }

  final estimates_ = <Estimate>[];
  bool proposeFails = false;

  // photos: a tiny in-memory server
  final photos_ = <JobPhoto>[];
  Object? reserveError;
  Object? confirmError;
  int reserves = 0;

  @override
  Future<List<JobPhoto>> photos(String jobId) async => List.of(photos_);

  @override
  Future<PhotoReservation> reservePhoto(
    String jobId, {
    required PhotoKind kind,
    required String contentType,
    required int sizeBytes,
  }) async {
    calls.add('reserve:${kind.name}:$contentType:$sizeBytes');
    reserves++;
    if (reserveError != null) throw reserveError!;
    final p = JobPhoto(
      id: 'p$reserves',
      kind: kind,
      status: PhotoStatus.requested,
      sizeBytes: sizeBytes,
    );
    return PhotoReservation(
      photo: p,
      uploadUrl: 'https://storage.test/put/p$reserves',
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );
  }

  @override
  Future<JobPhoto> confirmPhoto(String jobId, String photoId) async {
    calls.add('confirm:$photoId');
    if (confirmError != null) throw confirmError!;
    final p = JobPhoto(
      id: photoId,
      kind: PhotoKind.before,
      status: PhotoStatus.uploaded,
      sizeBytes: 1000,
    );
    photos_.add(p);
    return p;
  }

  @override
  Future<String> photoViewUrl(String jobId, String photoId) async =>
      'https://storage.test/get/$photoId';

  @override
  Future<List<Estimate>> estimates(String jobId) async => List.of(estimates_);

  @override
  Future<Estimate> propose(
    String jobId, {
    required EstimateKind kind,
    required String title,
    required int amountTenge,
    String? note,
    List<EstimateLine> lines = const [],
  }) async {
    calls.add('propose:$title:$amountTenge');
    if (proposeFails) throw const JobsApiException(500, 'internal_error');
    if (estimates_.any((e) => e.status == EstimateStatus.proposed)) {
      throw const JobsApiException(409, 'estimate_pending');
    }
    final e = Estimate(
      id: 'e${estimates_.length + 1}',
      kind: kind,
      title: title,
      amountTenge: amountTenge,
      note: note,
      status: EstimateStatus.proposed,
      lines: lines,
    );
    estimates_.add(e);
    return e;
  }

  // workspace: profile / reviews / disputes / support (in-memory server stand-ins)
  ProMe meData = const ProMe(
    name: 'Тестовый мастер',
    partnerName: 'Тестовая компания',
    available: true,
    publishedReviews: 0,
    totalReviews: 0,
    completedJobs: 0,
  );
  Object? meError;
  final reviewsData = <ProReview>[];
  final disputesData = <ProDispute>[];
  final disputeMsgs = <String, List<ThreadMsg>>{};
  final supportData = <SupportReq>[];
  final supportMsgs = <String, List<ThreadMsg>>{};

  @override
  Future<ProMe> me() async {
    if (meError != null) throw meError!;
    return meData;
  }

  bool acceptInviteCalled = false;
  bool acceptClearsError = false;

  @override
  Future<ProMe> acceptInvite() async {
    acceptInviteCalled = true;
    calls.add('acceptInvite');
    if (acceptClearsError) meError = null;
    return meData;
  }

  @override
  Future<ProMe> setAvailability(bool available) async {
    calls.add('availability:$available');
    meData = ProMe(
      name: meData.name,
      partnerName: meData.partnerName,
      available: available,
      ratingAvg: meData.ratingAvg,
      publishedReviews: meData.publishedReviews,
      totalReviews: meData.totalReviews,
      completedJobs: meData.completedJobs,
    );
    return meData;
  }

  final timeOffData = <ProTimeOff>[];
  Object? timeOffError;
  Object? addTimeOffError;
  Object? removeTimeOffError;

  @override
  Future<List<ProTimeOff>> timeOff() async {
    if (timeOffError != null) throw timeOffError!;
    return List.of(timeOffData);
  }

  @override
  Future<ProTimeOff> addTimeOff(DateTime startsOn, DateTime endsOn) async {
    calls.add('time-off-add:${startsOn.toIso8601String().substring(0, 10)}:${endsOn.toIso8601String().substring(0, 10)}');
    if (addTimeOffError != null) throw addTimeOffError!;
    final added = ProTimeOff(id: 'off-${timeOffData.length + 1}', startsOn: startsOn, endsOn: endsOn);
    timeOffData.add(added);
    return added;
  }

  @override
  Future<void> removeTimeOff(String id) async {
    calls.add('time-off-remove:$id');
    if (removeTimeOffError != null) throw removeTimeOffError!;
    timeOffData.removeWhere((p) => p.id == id);
  }

  final scheduleData = <ProScheduleDay>[];

  @override
  Future<List<ProScheduleDay>> companySchedule() async => List.of(scheduleData);

  final ownScheduleData = <ProScheduleDay>[];

  @override
  Future<List<ProScheduleDay>> ownSchedule() async => List.of(ownScheduleData);

  @override
  Future<List<ProReview>> reviews() async => List.of(reviewsData);

  @override
  Future<List<ProDispute>> disputes() async => List.of(disputesData);

  @override
  Future<List<ThreadMsg>> disputeMessages(String disputeId) async =>
      List.of(disputeMsgs[disputeId] ?? const []);

  @override
  Future<ThreadMsg> postDisputeMessage(
    String disputeId,
    String messageId,
    String body,
  ) async {
    calls.add('dispute-msg:$disputeId');
    final m = ThreadMsg(
      id: messageId,
      authorRole: 'pro',
      body: body,
      createdAt: DateTime(2026, 12, 8, 12),
    );
    disputeMsgs.putIfAbsent(disputeId, () => []).add(m);
    return m;
  }

  @override
  Future<List<SupportReq>> supportRequests() async => List.of(supportData);

  final supportIds = <String>[];
  bool loseSupportAnswer = false;

  @override
  Future<SupportReq> createSupport(
    String id, {
    required String category,
    required String message,
    String? bookingId,
  }) async {
    calls.add('support-create:$category');
    supportIds.add(id);
    if (loseSupportAnswer) {
      loseSupportAnswer = false;
      throw Exception('answer lost');
    }
    final existing = supportData.where((r) => r.id == id);
    if (existing.isNotEmpty) return existing.first;
    final r = SupportReq(
      id: id,
      category: category,
      bookingId: bookingId,
      message: message,
      status: 'open',
      createdAt: DateTime(2026, 12, 8, 12),
    );
    supportData.add(r);
    return r;
  }

  @override
  Future<List<ThreadMsg>> supportMessages(String supportId) async =>
      List.of(supportMsgs[supportId] ?? const []);

  @override
  Future<ThreadMsg> postSupportMessage(
    String supportId,
    String messageId,
    String body,
  ) async {
    calls.add('support-msg:$supportId');
    final m = ThreadMsg(
      id: messageId,
      authorRole: 'pro',
      body: body,
      createdAt: DateTime(2026, 12, 8, 12),
    );
    supportMsgs.putIfAbsent(supportId, () => []).add(m);
    return m;
  }

  @override
  Future<SupportReq> rescheduleRequest(
    String jobId, {
    required String requestedSlotIso,
    String? reason,
  }) async {
    calls.add('reschedule:$jobId');
    final r = SupportReq(
      id: 'sr-reschedule-$jobId',
      category: 'order',
      bookingId: jobId,
      message: 'RESCHEDULE_REQUESTED $requestedSlotIso ${reason ?? ''}',
      status: 'open',
      createdAt: DateTime(2026, 12, 8, 12),
    );
    supportData.add(r);
    return r;
  }

  @override
  Future<SupportReq> problemReport(
    String jobId, {
    required String reasonCode,
    required String comment,
  }) async {
    calls.add('problem:$jobId:$reasonCode');
    final r = SupportReq(
      id: 'sr-problem-$jobId',
      category: 'order',
      bookingId: jobId,
      message: 'PROBLEM_REPORTED reason=$reasonCode $comment',
      status: 'open',
      createdAt: DateTime(2026, 12, 8, 12),
    );
    supportData.add(r);
    return r;
  }

  @override
  Future<Estimate> withdraw(String jobId, String estimateId) async {
    final i = estimates_.indexWhere((e) => e.id == estimateId);
    final o = estimates_[i];
    estimates_[i] = Estimate(
      id: o.id,
      kind: o.kind,
      title: o.title,
      amountTenge: o.amountTenge,
      status: EstimateStatus.withdrawn,
    );
    return estimates_[i];
  }

  Completer<void>? listGate;

  @override
  Future<List<Job>> list() async {
    listCalls++;
    if (listGate != null) await listGate!.future;
    if (listError != null) throw listError!;
    return jobs;
  }

  String? lastDeclineReason;
  String? lastDeclineComment;

  @override
  Future<Object> act(
    String id,
    JobAction action, {
    String? declineReason,
    String? declineComment,
  }) async {
    calls.add('${action.name}:$id');
    if (action == JobAction.decline) {
      lastDeclineReason = declineReason;
      lastDeclineComment = declineComment;
    }
    if (gate != null) await gate!.future;
    final i = jobs.indexWhere((j) => j.id == id);
    if (stale) {
      stale = false;
      jobs = [job(JobStatus.completed, id: id)];
      throw const JobsApiException(409, 'invalid_state');
    }
    final j = jobs[i];
    if (action == JobAction.decline) {
      if (j.status != JobStatus.assigned && j.status != JobStatus.accepted) {
        throw const JobsApiException(409, 'invalid_state');
      }
      jobs = [...jobs]..removeAt(i);
      return JobHandedBack(id);
    }
    if (action == JobAction.complete &&
        estimates_.any((e) => e.status == EstimateStatus.proposed)) {
      throw const JobsApiException(409, 'estimate_pending');
    }
    final t = _next[action]!;
    if (j.status != t.$1) throw const JobsApiException(409, 'invalid_state');
    final upd = job(t.$2, id: id, version: j.version + 1);
    jobs = [...jobs]..[i] = upd;
    return upd;
  }

  @override
  Future<CallSession> requestCall(String jobId) async {
    calls.add('call:$jobId');
    final j = jobs.firstWhere((x) => x.id == jobId);
    return CallSession(
      id: 'call-$jobId',
      bookingId: jobId,
      customerName: j.customerName,
      status: 'requested',
      mode: 'mock',
    );
  }
}
