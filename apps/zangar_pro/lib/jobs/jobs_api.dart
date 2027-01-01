import 'package:http/http.dart' as http;
import 'package:zangar_design/zangar_design.dart' show CityTime, Feed;

import 'job_photo_api.dart';
import 'job_support_api.dart';
import 'jobs_contract.dart';
import 'jobs_transport.dart';
import 'models.dart';
import 'time_off.dart';
import 'own_hours.dart';
import 'work_report.dart';

export 'jobs_contract.dart';
export 'jobs_transport.dart' show AuthorizedSend;
export 'own_hours.dart';
export 'work_report.dart';

part 'payment_api.dart';
part 'problem_photo_api.dart';

/// Real implementation of the Pro part of the Home Services contract. No data is invented on the client.
class HttpJobsApi implements JobsApi, JobStagesApi, OwnHoursApi {
  HttpJobsApi({
    required this.baseUrl,
    required this.send,
    this.timeout = const Duration(seconds: 100),
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout; // Render Free may need about a minute to wake up

  static const _paths = {
    JobAction.accept: 'accept',
    JobAction.decline: 'decline',
    JobAction.depart: 'depart',
    JobAction.arrive: 'arrive',
    JobAction.start: 'start',
    JobAction.complete: 'complete',
  };

  late final _transport = JobsTransport(baseUrl, send, timeout);
  late final _support = JobSupportApi(_transport);
  late final _photos = JobPhotoApi(_transport);
  late final _timeOff = TimeOffApi(_transport);
  late final _report = WorkReportApi(_transport);

  @override
  Future<WorkReport> workReport(String jobId) => _report.read(jobId);

  @override
  Future<WorkStage> addStage(String jobId, String title, {required String key}) => _report.add(jobId, title, key);

  @override
  Future<WorkStage> advanceStage(String jobId, String stageId, StageStatus to) => _report.advance(jobId, stageId, to);

  @override
  Future<String> saveMasterComment(String jobId, String comment) => _report.saveComment(jobId, comment);

  @override
  Future<List<Job>> list() async {
    final body = await _transport.request('GET', 'jobs');
    return [
      for (final j in body as List<dynamic>) _job(j as Map<String, dynamic>),
    ];
  }

  @override
  Future<Object> act(
    String id,
    JobAction action, {
    String? declineReason,
    String? declineComment,
  }) async {
    final includeReason =
        action == JobAction.decline &&
        (declineReason != null || declineComment != null);
    final body = await _transport.request(
      'POST',
      'jobs/$id/${_paths[action]}',
      body: includeReason
          ? {'reason': declineReason, 'comment': declineComment}
          : null,
    ) as Map<String, dynamic>;
    if (body['status'] == 'declined') return JobHandedBack(id);
    return _job(body);
  }

  @override
  Future<CallSession> requestCall(String jobId) async {
    final body = await _transport.request(
      'POST',
      'jobs/$jobId/call',
    ) as Map<String, dynamic>;
    return CallSession(
      id: body['id'] as String,
      bookingId: body['bookingId'] as String,
      customerName: body['customerName'] as String?,
      status: body['status'] as String,
      mode: body['mode'] as String,
      expiresAt: body['expiresAt'] as String?,
    );
  }

  @override
  Future<Feed> notifications() async {
    final body = await _transport.request('GET', 'notifications');
    return Feed.fromJson(body as Map<String, dynamic>);
  }

  @override
  Future<void> markNotificationsRead() async {
    final res = await send(
      () => http.Request(
        'POST',
        Uri.parse('$baseUrl/api/v1/pro/notifications/read'),
      )..headers['Accept'] = 'application/json',
    ).timeout(timeout);
    if (res.statusCode != 204 && res.statusCode != 200) {
      throw JobsApiException(res.statusCode, 'http_${res.statusCode}');
    }
  }

  @override
  Future<List<Estimate>> estimates(String jobId) async {
    final body = await _transport.request('GET', 'jobs/$jobId/estimates');
    return [
      for (final j in body as List<dynamic>)
        _estimate(j as Map<String, dynamic>),
    ];
  }

  @override
  Future<Estimate> propose(
    String jobId, {
    required EstimateKind kind,
    required String title,
    required int amountTenge,
    String? note,
    List<EstimateLine> lines = const [],
  }) async {
    final body = await _transport.request(
      'POST',
      'jobs/$jobId/estimates',
      body: {
        'kind': kind.name,
        'title': title,
        'amountTenge': amountTenge,
        if (note != null && note.isNotEmpty) 'note': note,
        if (lines.isNotEmpty)
          'lines': [
            for (final l in lines)
              {
                'kind': l.kind.name,
                'title': l.title,
                'qty': l.qty,
                'unit': l.unit,
                'unitPriceTenge': l.unitPriceTenge,
              },
          ],
      },
      okStatus: 201,
    );
    return _estimate(body as Map<String, dynamic>);
  }

  @override
  Future<ProMe> me() async {
    final body = await _transport.request('GET', 'me');
    return _me(body as Map<String, dynamic>);
  }

  @override
  Future<ProMe> acceptInvite() async {
    final body = await _transport.request('POST', 'invite/accept');
    return _me(body as Map<String, dynamic>);
  }

  @override
  Future<ProMe> setAvailability(bool available) async {
    final body = await _transport.request(
      'PUT',
      'availability',
      body: {'available': available},
    );
    return _me(body as Map<String, dynamic>);
  }

  @override
  Future<List<ProReview>> reviews() async {
    final body = await _transport.request('GET', 'reviews');
    return [
      for (final j in body as List<dynamic>) _review(j as Map<String, dynamic>),
    ];
  }

  @override
  Future<List<ProDispute>> disputes() => _support.disputes();

  @override
  Future<List<ThreadMsg>> disputeMessages(String disputeId) =>
      _support.disputeMessages(disputeId);

  @override
  Future<ThreadMsg> postDisputeMessage(
    String disputeId,
    String messageId,
    String body,
  ) => _support.postDisputeMessage(disputeId, messageId, body);

  @override
  Future<List<SupportReq>> supportRequests() => _support.supportRequests();

  @override
  Future<SupportReq> createSupport(
    String id, {
    required String category,
    required String message,
    String? bookingId,
  }) => _support.createSupport(
    id,
    category: category,
    message: message,
    bookingId: bookingId,
  );

  @override
  Future<List<ThreadMsg>> supportMessages(String supportId) =>
      _support.supportMessages(supportId);

  @override
  Future<ThreadMsg> postSupportMessage(
    String supportId,
    String messageId,
    String body,
  ) => _support.postSupportMessage(supportId, messageId, body);

  @override
  Future<SupportReq> rescheduleRequest(
    String jobId, {
    required String requestedSlotIso,
    String? reason,
  }) => _support.rescheduleRequest(
    jobId,
    requestedSlotIso: requestedSlotIso,
    reason: reason,
  );

  @override
  Future<SupportReq> problemReport(
    String jobId, {
    required String reasonCode,
    required String comment,
  }) => _support.problemReport(jobId, reasonCode: reasonCode, comment: comment);

  @override
  Future<List<JobPhoto>> photos(String jobId) => _photos.photos(jobId);

  @override
  Future<PhotoReservation> reservePhoto(
    String jobId, {
    required PhotoKind kind,
    required String contentType,
    required int sizeBytes,
  }) => _photos.reservePhoto(
    jobId,
    kind: kind,
    contentType: contentType,
    sizeBytes: sizeBytes,
  );

  @override
  Future<JobPhoto> confirmPhoto(String jobId, String photoId) =>
      _photos.confirmPhoto(jobId, photoId);

  @override
  Future<String> photoViewUrl(String jobId, String photoId) =>
      _photos.photoViewUrl(jobId, photoId);

  @override
  Future<Estimate> withdraw(String jobId, String estimateId) async {
    final body = await _transport.request(
      'POST',
      'jobs/$jobId/estimates/$estimateId/withdraw',
    );
    return _estimate(body as Map<String, dynamic>);
  }

  static Estimate _estimate(Map<String, dynamic> j) => Estimate(
    id: j['id'] as String,
    kind: j['kind'] == 'extra' ? EstimateKind.extra : EstimateKind.estimate,
    title: j['title'] as String,
    amountTenge: (j['amountTenge'] as num).toInt(),
    note: j['note'] as String?,
    status: switch (j['status']) {
      'approved' => EstimateStatus.approved,
      'rejected' => EstimateStatus.rejected,
      'withdrawn' => EstimateStatus.withdrawn,
      _ => EstimateStatus.proposed,
    },
    lines: [
      for (final l in (j['lines'] as List<dynamic>?) ?? const [])
        _line(l as Map<String, dynamic>),
    ],
  );

  static EstimateLine _line(Map<String, dynamic> j) => EstimateLine(
    id: j['id'] as String?,
    kind: j['kind'] == 'material'
        ? EstimateLineKind.material
        : EstimateLineKind.service,
    title: j['title'] as String,
    qty: (j['qty'] as num).toInt(),
    unit: (j['unit'] as String?) ?? unitPieces,
    unitPriceTenge: (j['unitPriceTenge'] as num).toInt(),
  );

  static ProMe _me(Map<String, dynamic> j) => ProMe(
    name: j['name'] as String,
    partnerName: j['partnerName'] as String,
    available: j['available'] as bool,
    ratingAvg: (j['ratingAvg'] as num?)?.toDouble(),
    publishedReviews: (j['publishedReviews'] as num).toInt(),
    totalReviews: (j['totalReviews'] as num).toInt(),
    completedJobs: (j['completedJobs'] as num).toInt(),
    specialtyRu: j['specialtyRu'] as String?,
    specialtyKk: j['specialtyKk'] as String?,
    specialtyEn: j['specialtyEn'] as String?,
    verified: j['verified'] as bool? ?? false,
    experienceYears: (j['experienceYears'] as num?)?.toInt(),
  );

  static ProReview _review(Map<String, dynamic> j) => ProReview(
    id: j['id'] as String,
    bookingId: j['bookingId'] as String,
    orderNumber: j['orderNumber'] as String?,
    serviceTitle: j['serviceTitle'] as String,
    rating: (j['rating'] as num).toInt(),
    comment: j['comment'] as String?,
    punctual: j['punctual'] as bool?,
    quality: j['quality'] as bool?,
    tidy: j['tidy'] as bool?,
    published: j['published'] as bool,
    createdAt: CityTime.parse(j['createdAt'] as String),
  );

  @override
  Future<List<ProScheduleDay>> companySchedule() => _scheduleDays('days');

  @override
  Future<List<ProScheduleDay>> ownSchedule() => _scheduleDays('ownDays');

  Future<List<ProScheduleDay>> _scheduleDays(String field) async {
    final body = await _transport.request('GET', 'schedule');
    final days = (body as Map<String, dynamic>)[field] as List<dynamic>? ?? const [];
    return [
      for (final d in days)
        ProScheduleDay(
          weekday: ((d as Map<String, dynamic>)['weekday'] as num).toInt(),
          start: d['start'] as String,
          end: d['end'] as String,
        ),
    ];
  }

  @override
  Future<List<ProTimeOff>> timeOff() => _timeOff.list();

  @override
  Future<ProTimeOff> addTimeOff(DateTime startsOn, DateTime endsOn) => _timeOff.add(startsOn, endsOn);

  @override
  Future<void> removeTimeOff(String id) => _timeOff.remove(id);

  static Job _job(Map<String, dynamic> j) => Job(
    id: j['id'] as String,
    status: _status(j['status'] as String),
    serviceTitle: j['serviceTitle'] as String,
    slot: _wall(j['slot'] as String),
    slotEnd: j['slotEnd'] == null ? null : _wall(j['slotEnd'] as String),
    startedAt: j['startedAt'] == null ? null : _wall(j['startedAt'] as String),
    acceptedAt: j['acceptedAt'] == null
        ? null
        : _wall(j['acceptedAt'] as String),
    enRouteAt: j['enRouteAt'] == null ? null : _wall(j['enRouteAt'] as String),
    arrivedAt: j['arrivedAt'] == null ? null : _wall(j['arrivedAt'] as String),
    street: (j['street'] as String?) ?? '',
    apartment: (j['apartment'] as String?) ?? '',
    note: j['note'] as String?,
    version: (j['version'] as num?)?.toInt() ?? 0,
    latitude: (j['latitude'] as num?)?.toDouble(),
    longitude: (j['longitude'] as num?)?.toDouble(),
    customerName: j['customerName'] as String?,
    cancelReasonCategory: j['cancelReasonCategory'] as String?,
    orderNumber: j['orderNumber'] as String?,
    materialsNeeded: j['materialsNeeded'] as bool? ?? false,
  );

  static JobStatus _status(String s) => switch (s) {
    'assigned' => JobStatus.assigned,
    'accepted' => JobStatus.accepted,
    'en_route' => JobStatus.enRoute,
    'arrived' => JobStatus.arrived,
    'in_progress' => JobStatus.inProgress,
    'completed' => JobStatus.completed,
    'cancelled' => JobStatus.cancelled,
    _ => throw JobsApiException(200, 'unknown_status:$s'),
  };

  /// The wall clock of the service city, independent of the phone's time zone.
  static DateTime _wall(String iso) =>
      CityTime.tryParse(iso) ?? (throw JobsApiException(200, 'bad_time'));
}
