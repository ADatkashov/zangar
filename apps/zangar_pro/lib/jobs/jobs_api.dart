import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'package:zangar_design/zangar_design.dart' show Feed;

import 'models.dart';

/// Sends an authenticated request (the real app passes `IdentitySession.send`: Bearer token, one refresh and retry on 401).
typedef AuthorizedSend = Future<http.Response> Function(
  http.BaseRequest Function() build,
);

abstract class JobsApi {
  Future<List<Job>> list();

  /// Returns the updated job, or [JobHandedBack] after `decline`.
  /// [declineReason]/[declineComment] are sent only for the decline action (ref 23):
  /// both optional for backward compatibility with older servers.
  Future<Object> act(
    String id,
    JobAction action, {
    String? declineReason,
    String? declineComment,
  });

  /// B2: opens (or reuses) a platform-mediated call session to this job's customer.
  Future<CallSession> requestCall(String jobId);

  /// Assignments and changes made by others on the specialist's jobs.
  Future<Feed> notifications();
  Future<void> markNotificationsRead();

  Future<List<Estimate>> estimates(String jobId);
  Future<Estimate> propose(
    String jobId, {
    required EstimateKind kind,
    required String title,
    required int amountTenge,
    String? note,
    List<EstimateLine> lines = const [],
  });
  Future<Estimate> withdraw(String jobId, String estimateId);

  /// The direct payment of a job: amount, method, status and whether this specialist may confirm receipt.
  Future<OrderPayment> payment(String jobId);

  /// The specialist states the money was received (idempotent). 403 `not_collector` without the grant,
  /// 409 `amount_mismatch` when the server's amount differs.
  Future<OrderPayment> confirmPayment(
    String jobId, {
    required int amountTenge,
    required PaymentMethod method,
  });

  // ---- specialist workspace (profile, reviews, disputes, support) ---------------------------------------------------

  Future<ProMe> me();

  /// B13: accepts a company invitation with this account's verified phone (auto-link).
  Future<ProMe> acceptInvite();

  Future<ProMe> setAvailability(bool available);

  /// The employing partner's working schedule (empty = every day within offer hours).
  Future<List<ProScheduleDay>> companySchedule();
  Future<List<ProReview>> reviews();
  Future<List<ProDispute>> disputes();
  Future<List<ThreadMsg>> disputeMessages(String disputeId);
  Future<ThreadMsg> postDisputeMessage(
    String disputeId,
    String messageId,
    String body,
  );

  Future<List<SupportReq>> supportRequests();
  Future<SupportReq> createSupport(
    String id, {
    required String category,
    required String message,
    String? bookingId,
  });
  Future<List<ThreadMsg>> supportMessages(String supportId);
  Future<ThreadMsg> postSupportMessage(
    String supportId,
    String messageId,
    String body,
  );

  /// Records a reschedule request for the company (the company decides); returns the created support request.
  Future<SupportReq> rescheduleRequest(
    String jobId, {
    required String requestedSlotIso,
    String? reason,
  });

  /// Records a problem report for the company; returns the created support request.
  Future<SupportReq> problemReport(
    String jobId, {
    required String reasonCode,
    required String comment,
  });

  Future<List<JobPhoto>> photos(String jobId);

  /// Reserves a slot (arrived or in_progress). 503 while the environment has no object storage; nothing is stored then.
  Future<PhotoReservation> reservePhoto(
    String jobId, {
    required PhotoKind kind,
    required String contentType,
    required int sizeBytes,
  });

  /// Asks the server to verify the object in storage; only then is the photo `uploaded`.
  Future<JobPhoto> confirmPhoto(String jobId, String photoId);

  /// Short-lived read URL of an uploaded photo.
  Future<String> photoViewUrl(String jobId, String photoId);
}

/// Real implementation of the Pro part of the Home Services contract. No data is invented on the client.
class HttpJobsApi implements JobsApi {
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

  Future<Object?> _json(
    http.BaseRequest Function() build, {
    int okStatus = 200,
    int? alsoOk,
  }) async {
    final http.Response res;
    try {
      res = await send(build).timeout(timeout);
    } on SocketException {
      // IOClient wraps socket failures into a ClientException that implements
      // SocketException, so this one clause covers raw and wrapped failures.
      throw const JobsApiException(0, 'offline');
    }
    if (res.statusCode == okStatus || res.statusCode == alsoOk) {
      return res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    }
    var code = 'http_${res.statusCode}';
    String? cid;
    try {
      final p = jsonDecode(utf8.decode(res.bodyBytes));
      if (p is Map) {
        code = (p['code'] as String?) ?? code;
        cid = p['correlationId'] as String?;
      }
    } on FormatException {
      // not a problem body (proxy page, cold start): keep the status-based code
    }
    throw JobsApiException(res.statusCode, code, cid);
  }

  @override
  Future<List<Job>> list() async {
    final body = await _json(
      () =>
          http.Request('GET', Uri.parse('$baseUrl/api/v1/pro/jobs'))
            ..headers['Accept'] = 'application/json',
    );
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
    final body = await _json(
      () {
        final req = http.Request(
          'POST',
          Uri.parse('$baseUrl/api/v1/pro/jobs/$id/${_paths[action]}'),
        )..headers['Accept'] = 'application/json';
        if (action == JobAction.decline &&
            (declineReason != null || declineComment != null)) {
          req.headers['Content-Type'] = 'application/json';
          req.body = jsonEncode({
            'reason': declineReason,
            'comment': declineComment,
          });
        }
        return req;
      },
    ) as Map<String, dynamic>;
    if (body['status'] == 'declined') return JobHandedBack(id);
    return _job(body);
  }

  @override
  Future<CallSession> requestCall(String jobId) async {
    final body = await _json(
      () => http.Request(
        'POST',
        Uri.parse('$baseUrl/api/v1/pro/jobs/$jobId/call'),
      )..headers['Accept'] = 'application/json',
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
    final body = await _json(
      () =>
          http.Request('GET', Uri.parse('$baseUrl/api/v1/pro/notifications'))
            ..headers['Accept'] = 'application/json',
    );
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
    final body = await _json(
      () => http.Request(
        'GET',
        Uri.parse('$baseUrl/api/v1/pro/jobs/$jobId/estimates'),
      )..headers['Accept'] = 'application/json',
    );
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
    final body = await _json(
      () =>
          http.Request(
              'POST',
              Uri.parse('$baseUrl/api/v1/pro/jobs/$jobId/estimates'),
            )
            ..headers['Accept'] = 'application/json'
            ..headers['Content-Type'] = 'application/json'
            ..body = jsonEncode({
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
            }),
      okStatus: 201,
    );
    return _estimate(body as Map<String, dynamic>);
  }

  @override
  Future<ProMe> me() async {
    final body = await _json(
      () =>
          http.Request('GET', Uri.parse('$baseUrl/api/v1/pro/me'))
            ..headers['Accept'] = 'application/json',
    );
    return _me(body as Map<String, dynamic>);
  }

  @override
  Future<ProMe> acceptInvite() async {
    final body = await _json(
      () => http.Request('POST', Uri.parse('$baseUrl/api/v1/pro/invite/accept'))
        ..headers['Accept'] = 'application/json',
    );
    return _me(body as Map<String, dynamic>);
  }

  @override
  Future<ProMe> setAvailability(bool available) async {
    final body = await _json(
      () => http.Request('PUT', Uri.parse('$baseUrl/api/v1/pro/availability'))
        ..headers['Accept'] = 'application/json'
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'available': available}),
    );
    return _me(body as Map<String, dynamic>);
  }

  @override
  Future<List<ProReview>> reviews() async {
    final body = await _json(
      () =>
          http.Request('GET', Uri.parse('$baseUrl/api/v1/pro/reviews'))
            ..headers['Accept'] = 'application/json',
    );
    return [
      for (final j in body as List<dynamic>) _review(j as Map<String, dynamic>),
    ];
  }

  @override
  Future<List<ProDispute>> disputes() async {
    final body = await _json(
      () =>
          http.Request('GET', Uri.parse('$baseUrl/api/v1/pro/disputes'))
            ..headers['Accept'] = 'application/json',
    );
    return [
      for (final j in body as List<dynamic>)
        ProDispute.fromJson(j as Map<String, dynamic>),
    ];
  }

  @override
  Future<List<ThreadMsg>> disputeMessages(String disputeId) async {
    final body = await _json(
      () => http.Request(
        'GET',
        Uri.parse('$baseUrl/api/v1/pro/disputes/$disputeId/messages'),
      )..headers['Accept'] = 'application/json',
    );
    return [
      for (final j in body as List<dynamic>)
        _threadMsg(j as Map<String, dynamic>),
    ];
  }

  @override
  Future<ThreadMsg> postDisputeMessage(
    String disputeId,
    String messageId,
    String body,
  ) async {
    final r = await _json(
      () =>
          http.Request(
              'POST',
              Uri.parse('$baseUrl/api/v1/pro/disputes/$disputeId/messages'),
            )
            ..headers['Accept'] = 'application/json'
            ..headers['Content-Type'] = 'application/json'
            ..body = jsonEncode({'id': messageId, 'body': body}),
      alsoOk: 200,
    );
    return _threadMsg(r as Map<String, dynamic>);
  }

  @override
  Future<List<SupportReq>> supportRequests() async {
    final body = await _json(
      () =>
          http.Request('GET', Uri.parse('$baseUrl/api/v1/pro/support-requests'))
            ..headers['Accept'] = 'application/json',
    );
    return [
      for (final j in body as List<dynamic>)
        _support(j as Map<String, dynamic>),
    ];
  }

  @override
  Future<SupportReq> createSupport(
    String id, {
    required String category,
    required String message,
    String? bookingId,
  }) async {
    final body = await _json(
      () =>
          http.Request(
              'PUT',
              Uri.parse('$baseUrl/api/v1/pro/support-requests/$id'),
            )
            ..headers['Accept'] = 'application/json'
            ..headers['Content-Type'] = 'application/json'
            ..body = jsonEncode({
              'category': category,
              'message': message,
              'bookingId': ?bookingId,
            }),
      okStatus: 201,
      alsoOk: 200,
    );
    return _support(body as Map<String, dynamic>);
  }

  @override
  Future<List<ThreadMsg>> supportMessages(String supportId) async {
    final body = await _json(
      () => http.Request(
        'GET',
        Uri.parse('$baseUrl/api/v1/pro/support-requests/$supportId/messages'),
      )..headers['Accept'] = 'application/json',
    );
    return [
      for (final j in body as List<dynamic>)
        _threadMsg(j as Map<String, dynamic>),
    ];
  }

  @override
  Future<ThreadMsg> postSupportMessage(
    String supportId,
    String messageId,
    String body,
  ) async {
    final r = await _json(
      () =>
          http.Request(
              'POST',
              Uri.parse(
                '$baseUrl/api/v1/pro/support-requests/$supportId/messages',
              ),
            )
            ..headers['Accept'] = 'application/json'
            ..headers['Content-Type'] = 'application/json'
            ..body = jsonEncode({'id': messageId, 'body': body}),
      alsoOk: 200,
    );
    return _threadMsg(r as Map<String, dynamic>);
  }

  @override
  Future<SupportReq> rescheduleRequest(
    String jobId, {
    required String requestedSlotIso,
    String? reason,
  }) async {
    final body = await _json(
      () =>
          http.Request(
              'POST',
              Uri.parse('$baseUrl/api/v1/pro/jobs/$jobId/reschedule-request'),
            )
            ..headers['Accept'] = 'application/json'
            ..headers['Content-Type'] = 'application/json'
            ..body = jsonEncode({
              'requestedSlot': requestedSlotIso,
              if (reason != null && reason.trim().isNotEmpty)
                'reason': reason.trim(),
            }),
      okStatus: 201,
    );
    return _support(body as Map<String, dynamic>);
  }

  @override
  Future<SupportReq> problemReport(
    String jobId, {
    required String reasonCode,
    required String comment,
  }) async {
    final body = await _json(
      () =>
          http.Request(
              'POST',
              Uri.parse('$baseUrl/api/v1/pro/jobs/$jobId/problem'),
            )
            ..headers['Accept'] = 'application/json'
            ..headers['Content-Type'] = 'application/json'
            ..body = jsonEncode({
              'reason': reasonCode,
              'comment': comment.trim(),
            }),
      okStatus: 201,
    );
    return _support(body as Map<String, dynamic>);
  }

  @override
  Future<Estimate> withdraw(String jobId, String estimateId) async {
    final body = await _json(
      () => http.Request(
        'POST',
        Uri.parse(
          '$baseUrl/api/v1/pro/jobs/$jobId/estimates/$estimateId/withdraw',
        ),
      )..headers['Accept'] = 'application/json',
    );
    return _estimate(body as Map<String, dynamic>);
  }

  @override
  Future<List<JobPhoto>> photos(String jobId) async {
    final body = await _json(
      () => http.Request(
        'GET',
        Uri.parse('$baseUrl/api/v1/pro/jobs/$jobId/photos'),
      )..headers['Accept'] = 'application/json',
    );
    return [
      for (final j in body as List<dynamic>) _photo(j as Map<String, dynamic>),
    ];
  }

  @override
  Future<PhotoReservation> reservePhoto(
    String jobId, {
    required PhotoKind kind,
    required String contentType,
    required int sizeBytes,
  }) async {
    final body = await _json(
      () =>
          http.Request(
              'POST',
              Uri.parse('$baseUrl/api/v1/pro/jobs/$jobId/photos'),
            )
            ..headers['Accept'] = 'application/json'
            ..headers['Content-Type'] = 'application/json'
            ..body = jsonEncode({
              'kind': kind.name,
              'contentType': contentType,
              'sizeBytes': sizeBytes,
            }),
      okStatus: 201,
    ) as Map<String, dynamic>;
    return PhotoReservation(
      photo: _photo(body['photo'] as Map<String, dynamic>),
      uploadUrl: body['uploadUrl'] as String,
      expiresAt: DateTime.parse(body['expiresAt'] as String),
    );
  }

  @override
  Future<JobPhoto> confirmPhoto(String jobId, String photoId) async {
    final body = await _json(
      () => http.Request(
        'POST',
        Uri.parse('$baseUrl/api/v1/pro/jobs/$jobId/photos/$photoId/confirm'),
      )..headers['Accept'] = 'application/json',
    );
    return _photo(body as Map<String, dynamic>);
  }

  @override
  Future<String> photoViewUrl(String jobId, String photoId) async {
    final body = await _json(
      () => http.Request(
        'GET',
        Uri.parse('$baseUrl/api/v1/pro/jobs/$jobId/photos/$photoId/view'),
      )..headers['Accept'] = 'application/json',
    );
    return (body as Map<String, dynamic>)['url'] as String;
  }

  @override
  Future<OrderPayment> payment(String jobId) async {
    final body = await _json(
      () => http.Request(
        'GET',
        Uri.parse('$baseUrl/api/v1/pro/jobs/$jobId/payment'),
      )..headers['Accept'] = 'application/json',
    );
    return OrderPayment.fromJson(body as Map<String, dynamic>);
  }

  @override
  Future<OrderPayment> confirmPayment(
    String jobId, {
    required int amountTenge,
    required PaymentMethod method,
  }) async {
    final body = await _json(
      () =>
          http.Request(
              'POST',
              Uri.parse('$baseUrl/api/v1/pro/jobs/$jobId/payment/confirm'),
            )
            ..headers['Accept'] = 'application/json'
            ..headers['Content-Type'] = 'application/json'
            ..body = jsonEncode({
              'amountTenge': amountTenge,
              'method': method.wire,
            }),
    );
    return OrderPayment.fromJson(body as Map<String, dynamic>);
  }

  static JobPhoto _photo(Map<String, dynamic> j) => JobPhoto(
    id: j['id'] as String,
    kind: PhotoKind.values.firstWhere(
      (k) => k.name == j['kind'],
      orElse: () => PhotoKind.evidence,
    ),
    status: j['status'] == 'uploaded'
        ? PhotoStatus.uploaded
        : PhotoStatus.requested,
    sizeBytes: (j['sizeBytes'] as num).toInt(),
  );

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
    unit: (j['unit'] as String?) ?? 'шт',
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
    createdAt: DateTime.parse(j['createdAt'] as String),
  );

  static ThreadMsg _threadMsg(Map<String, dynamic> j) => ThreadMsg(
    id: j['id'] as String,
    authorRole: j['authorRole'] as String,
    body: j['body'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String),
  );

  static SupportReq _support(Map<String, dynamic> j) => SupportReq(
    id: j['id'] as String,
    category: j['category'] as String,
    bookingId: j['bookingId'] as String?,
    message: j['message'] as String,
    status: j['status'] as String,
    reply: j['reply'] as String?,
    createdAt: DateTime.parse(j['createdAt'] as String),
  );

  @override
  Future<List<ProScheduleDay>> companySchedule() async {
    final body = await _json(
      () =>
          http.Request('GET', Uri.parse('$baseUrl/api/v1/pro/schedule'))
            ..headers['Accept'] = 'application/json',
    );
    final days =
        (body as Map<String, dynamic>)['days'] as List<dynamic>? ?? const [];
    return [
      for (final d in days)
        ProScheduleDay(
          weekday: ((d as Map<String, dynamic>)['weekday'] as num).toInt(),
          start: d['start'] as String,
          end: d['end'] as String,
        ),
    ];
  }

  static Job _job(Map<String, dynamic> j) => Job(
    id: j['id'] as String,
    status: _status(j['status'] as String),
    serviceTitle: j['serviceTitle'] as String,
    slot: _wall(j['slot'] as String),
    slotEnd: j['slotEnd'] == null ? null : _wall(j['slotEnd'] as String),
    startedAt: j['startedAt'] == null ? null : _wall(j['startedAt'] as String),
    acceptedAt: j['acceptedAt'] == null ? null : _wall(j['acceptedAt'] as String),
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

  static final _wallRe = RegExp(r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)');

  /// The wire time carries the Almaty offset; show its wall clock, independent of the phone's time zone.
  static DateTime _wall(String iso) {
    final m = _wallRe.firstMatch(iso);
    if (m == null) throw JobsApiException(200, 'bad_time');
    return DateTime(
      int.parse(m[1]!),
      int.parse(m[2]!),
      int.parse(m[3]!),
      int.parse(m[4]!),
      int.parse(m[5]!),
    );
  }
}
