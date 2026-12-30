import 'dart:convert';
import 'package:http/http.dart' as http;

import 'package:zangar_design/zangar_design.dart' show CityTime, Feed;

import '../config.dart';
import 'members_api.dart';
import 'models.dart';

/// Sends an authenticated request (the real app passes `IdentitySession.send`: Bearer token, one refresh and retry on 401).
typedef AuthorizedSend = Future<http.Response> Function(http.BaseRequest Function() build);

/// The partner's decline choice (B3): a reason code from the server taxonomy plus an optional comment.
typedef DeclineChoice = ({String reason, String? comment});

abstract class OrdersApi {
  Future<List<Order>> list();
  Future<List<Specialist>> specialists();
  Future<Order> act(String id, OrderAction action, {String? declineReason, String? declineComment});

  /// Aggregates of one own specialist (completed/live orders, published reviews); 404 for another tenant's.
  Future<SpecialistStats> specialistStats(String specialistId);

  /// Adds a specialist by name (the login account is linked by ZANGAR). Profile fields are optional.
  Future<Specialist> addSpecialist(String name, {String? phone, String? specialtyRu, String? specialtyKk, String? specialtyEn, int? experienceYears});

  /// B13: invites a master by phone; pending until the master confirms in ZANGAR Pro.
  Future<Specialist> inviteSpecialist(String name,
      {required String phone, String? specialtyRu, String? specialtyKk, String? specialtyEn, int? experienceYears});

  /// Refreshes an outstanding invitation (new 7-day window).
  Future<Specialist> resendInvite(String specialistId);
  Future<Specialist> updateSpecialist(String id,
      {required String name,
      required bool active,
      required bool available,
      String? phone,
      String? specialtyRu,
      String? specialtyKk,
      String? specialtyEn,
      int? experienceYears});

  /// Working days; empty = no schedule (every day within each service's hours).
  Future<List<WorkDay>> schedule();
  Future<List<WorkDay>> saveSchedule(List<WorkDay> days);

  /// Weekly hours of one own specialist; empty = no personal restriction.
  Future<List<WorkDay>> specialistSchedule(String specialistId);
  Future<List<WorkDay>> saveSpecialistSchedule(String specialistId, List<WorkDay> days);

  /// Assigns or replaces the specialist.
  Future<Order> assign(String id, String specialistId);

  /// The customer's review and reports of a (completed) order. Read-only for the partner.
  Future<OrderFeedback> feedback(String id);

  /// Partner-visible history of one order (action, from/to status, actor role, time). No subjects or details.
  Future<List<OrderEvent>> events(String id);

  /// All disputes of the company's bookings, newest first; [status] narrows when given.
  Future<List<PartnerDisputeItem>> partnerDisputes({String? status});

  /// The dispute thread of one own booking (messages oldest first, with photo metadata).
  Future<List<ThreadMessage>> partnerDisputeMessages(String bookingId, String disputeId);

  /// Adds a business message to an open dispute; the client-generated [id] makes a retry replay.
  Future<({ThreadMessage message, bool created})> partnerPostDisputeMessage(String bookingId, String disputeId,
      {required String id, required String body, List<String> photoIds = const []});

  /// Reserves a thread photo for this dispute; the upload URL is a credential.
  Future<ThreadPhotoUploadTicket> partnerReserveDisputePhoto(String bookingId, String disputeId, {required String contentType, required int sizeBytes});

  /// Marks a reserved thread photo uploaded once storage holds it (idempotent).
  Future<ThreadPhoto> partnerConfirmDisputePhoto(String bookingId, String disputeId, String photoId);

  /// A fresh short-lived read URL of one uploaded thread photo. A credential: ask per view.
  Future<String> partnerDisputePhotoUrl(String bookingId, String disputeId, String photoId);

  /// The company's own finance over its settlement legs (today + all-time payable net of refunds).
  Future<PartnerFinance> financeSummary();

  /// Team aggregates for an inclusive day range (ref 52); implementers without the endpoint may throw.
  Future<TeamStats> teamStats(DateTime from, DateTime to) => throw UnimplementedError('teamStats');

  /// New requests and changes made by others on the partner's requests.
  Future<Feed> notifications();
  Future<void> markNotificationsRead();

  /// Price proposals of the specialist (read-only for the partner).
  Future<List<OrderEstimate>> estimates(String id);

  /// Every grid slot of a day for the service (busy and past ones are marked unavailable).
  Future<List<OrderSlot>> slots(String serviceId, DateTime day);

  /// Moves the order to another slot returned by [slots].
  Future<Order> reschedule(String id, String slotStart, String reason);

  /// Photos of the order that the specialist uploaded and the server confirmed (metadata only).
  Future<List<OrderPhoto>> photos(String id);

  /// A fresh short-lived read URL of one photo. A credential: ask on every view, never store or log it.
  Future<String> photoViewUrl(String id, String photoId);

  /// Asks the platform to connect us with this order's customer (B2 call-through).
  /// No phone number crosses this API; on DEV the provider is a mock that places no call.
  Future<CallSession> requestCall(String orderId);
}

/// Real implementation of the partner part of the Home Services contract. The tenant is resolved by the server from the token.
class HttpOrdersApi implements OrdersApi, MembersApi {
  Future<Map<String,dynamic>> report(String from,String to) async {
    final path = Uri(path: '/api/v1/partner/finance/report', queryParameters: {'from':from,'to':to});
    return await _json(() => _req('GET',path.toString())) as Map<String,dynamic>;
  }

  HttpOrdersApi({required this.baseUrl, required this.send, this.timeout = AppConfig.requestTimeout, this.readSelfId});

  final String? Function()? readSelfId;

  @override
  String? get selfId => readSelfId?.call();

  @override
  Future<List<PartnerMember>> members() async {
    final body = await _json(() => _req('GET', '/api/v1/partner/members'));
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        (id: j['id'] as String, role: j['role'] as String, joinedAt: _wall(j['joinedAt'] as String), specialistId: j['specialistId'] as String?),
    ];
  }

  @override
  Future<void> removeMember(String id) async {
    await _json(() => _req('DELETE', '/api/v1/partner/members/${Uri.encodeComponent(id)}'), ok: const {204});
  }

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout; // Render Free may need about a minute to wake up

  Future<Object?> _json(http.BaseRequest Function() build, {Set<int> ok = const {200}}) async {
    final res = await send(build).timeout(timeout);
    if (ok.contains(res.statusCode)) return res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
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
    throw OrdersApiException(res.statusCode, code, cid);
  }

  http.Request _req(String method, String path) => http.Request(method, Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json';

  @override
  Future<List<Order>> list() async {
    final body = await _json(() => _req('GET', '/api/v1/partner/booking-requests'));
    return [for (final j in body as List<dynamic>) _order(j as Map<String, dynamic>)];
  }

  @override
  Future<List<Specialist>> specialists() async {
    final body = await _json(() => _req('GET', '/api/v1/partner/specialists'));
    return [for (final j in body as List<dynamic>) _specialist(j as Map<String, dynamic>)];
  }

  static Specialist _specialist(Map<String, dynamic> j) => Specialist(
        id: j['id'] as String,
        name: j['name'] as String,
        linked: (j['linked'] as bool?) ?? false,
        active: (j['active'] as bool?) ?? true,
        available: (j['available'] as bool?) ?? true,
        inviteStatus: j['inviteStatus'] as String?,
        phone: j['phone'] as String?,
        specialtyRu: j['specialtyRu'] as String?,
        specialtyKk: j['specialtyKk'] as String?,
        specialtyEn: j['specialtyEn'] as String?,
        experienceYears: (j['experienceYears'] as num?)?.toInt(),
      );

  @override
  Future<SpecialistStats> specialistStats(String specialistId) async {
    final j = await _json(() => _req('GET', '/api/v1/partner/specialists/$specialistId/stats')) as Map<String, dynamic>;
    return SpecialistStats(
      specialistId: j['specialistId'] as String,
      completedOrders: (j['completedOrders'] as num).toInt(),
      activeOrders: (j['activeOrders'] as num).toInt(),
      publishedReviews: (j['publishedReviews'] as num).toInt(),
      ratingAvg: (j['ratingAvg'] as num?)?.toDouble(),
    );
  }

  static Map<String, Object?> _specialistBody(String name,
      {String? phone, String? specialtyRu, String? specialtyKk, String? specialtyEn, int? experienceYears}) {
    String? clean(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
    return {
      'name': name.trim(),
      'phone': ?clean(phone),
      'specialtyRu': ?clean(specialtyRu),
      'specialtyKk': ?clean(specialtyKk),
      'specialtyEn': ?clean(specialtyEn),
      'experienceYears': ?experienceYears,
    };
  }

  @override
  Future<Specialist> addSpecialist(String name, {String? phone, String? specialtyRu, String? specialtyKk, String? specialtyEn, int? experienceYears}) async {
    final body = await _json(() => _req('POST', '/api/v1/partner/specialists')
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(_specialistBody(name, phone: phone, specialtyRu: specialtyRu, specialtyKk: specialtyKk, specialtyEn: specialtyEn, experienceYears: experienceYears)), ok: const {200, 201});
    return _specialist(body as Map<String, dynamic>);
  }

  @override
  Future<Specialist> inviteSpecialist(String name,
      {required String phone, String? specialtyRu, String? specialtyKk, String? specialtyEn, int? experienceYears}) async {
    final body = await _json(() => _req('POST', '/api/v1/partner/specialists/invite')
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(_specialistBody(name, phone: phone, specialtyRu: specialtyRu, specialtyKk: specialtyKk, specialtyEn: specialtyEn, experienceYears: experienceYears)), ok: const {200, 201});
    return _specialist(body as Map<String, dynamic>);
  }

  @override
  Future<Specialist> resendInvite(String specialistId) async {
    final body = await _json(() => _req('POST', '/api/v1/partner/specialists/$specialistId/invite/resend'));
    return _specialist(body as Map<String, dynamic>);
  }

  @override
  Future<Specialist> updateSpecialist(String id,
      {required String name,
      required bool active,
      required bool available,
      String? phone,
      String? specialtyRu,
      String? specialtyKk,
      String? specialtyEn,
      int? experienceYears}) async {
    final body = await _json(() => _req('PUT', '/api/v1/partner/specialists/$id')
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({
        ..._specialistBody(name, phone: phone, specialtyRu: specialtyRu, specialtyKk: specialtyKk, specialtyEn: specialtyEn, experienceYears: experienceYears),
        'active': active,
        'available': available,
      }));
    return _specialist(body as Map<String, dynamic>);
  }

  static List<WorkDay> _days(Object? body) => [
        for (final j in ((body as Map<String, dynamic>)['days'] as List<dynamic>).cast<Map<String, dynamic>>())
          WorkDay(weekday: (j['weekday'] as num).toInt(), start: j['start'] as String, end: j['end'] as String),
      ];

  @override
  Future<List<WorkDay>> schedule() async => _days(await _json(() => _req('GET', '/api/v1/partner/schedule')));

  @override
  Future<List<WorkDay>> saveSchedule(List<WorkDay> days) async => _days(await _json(() => _req('PUT', '/api/v1/partner/schedule')
    ..headers['Content-Type'] = 'application/json'
    ..body = jsonEncode({'days': [for (final d in days) {'weekday': d.weekday, 'start': d.start, 'end': d.end}]})));

  @override
  Future<List<WorkDay>> specialistSchedule(String specialistId) async =>
      _days(await _json(() => _req('GET', '/api/v1/partner/specialists/$specialistId/schedule')));

  @override
  Future<List<WorkDay>> saveSpecialistSchedule(String specialistId, List<WorkDay> days) async =>
      _days(await _json(() => _req('PUT', '/api/v1/partner/specialists/$specialistId/schedule')
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode({'days': [for (final d in days) {'weekday': d.weekday, 'start': d.start, 'end': d.end}]})));

  @override
  Future<Order> act(String id, OrderAction action, {String? declineReason, String? declineComment}) async {
    final req = _req('POST', '/api/v1/partner/booking-requests/$id/${action.name}');
    if (action == OrderAction.decline && (declineReason != null || declineComment != null)) {
      final payload = <String, String>{};
      if (declineReason != null) payload['reason'] = declineReason;
      if (declineComment != null) payload['comment'] = declineComment;
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(payload);
    }
    final body = await _json(() => req);
    return _order(body as Map<String, dynamic>);
  }

  @override
  Future<Order> assign(String id, String specialistId) async {
    final body = await _json(() => _req('POST', '/api/v1/partner/booking-requests/$id/assign')
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({'specialistId': specialistId}));
    return _order(body as Map<String, dynamic>);
  }

  @override
  Future<OrderFeedback> feedback(String id) async {
    OrderReview? review;
    try {
      final j = await _json(() => _req('GET', '/api/v1/partner/booking-requests/$id/review')) as Map<String, dynamic>;
      review = OrderReview(rating: (j['rating'] as num).toInt(), comment: (j['comment'] as String?) ?? '', createdAt: _wall(j['createdAt'] as String));
    } on OrdersApiException catch (e) {
      if (!(e.status == 404 && e.code == 'review_not_found')) rethrow; // no review yet is a normal state
    }
    final body = await _json(() => _req('GET', '/api/v1/partner/booking-requests/$id/disputes'));
    return OrderFeedback(review: review, disputes: [
      for (final j in body as List<dynamic>)
        OrderDispute(
          id: (j as Map<String, dynamic>)['id'] as String? ?? '',
          reason: j['reason'] as String? ?? 'other',
          description: (j['description'] as String?) ?? '',
          status: _disputeStatus(j['status'] as String?),
          resolution: j['resolution'] as String?,
          createdAt: _wall(j['createdAt'] as String),
          resolvedAt: j['resolvedAt'] == null ? null : _wall(j['resolvedAt'] as String),
        ),
    ]);
  }

  @override
  Future<List<OrderEvent>> events(String id) async {
    final body = await _json(() => _req('GET', '/api/v1/partner/booking-requests/$id/events'));
    return [
      for (final j in body as List<dynamic>)
        OrderEvent(
          action: (j as Map<String, dynamic>)['action'] as String,
          fromStatus: j['fromStatus'] as String?,
          toStatus: j['toStatus'] as String?,
          actorRole: (j['actorRole'] as String?) ?? '',
          at: _wall(j['at'] as String),
        ),
    ];
  }

  static DisputeStatus _disputeStatus(String? s) => switch (s) {
        'resolved' => DisputeStatus.resolved,
        'rejected' => DisputeStatus.rejected,
        'cancelled' => DisputeStatus.cancelled,
        _ => DisputeStatus.open,
      };

  @override
  Future<List<PartnerDisputeItem>> partnerDisputes({String? status}) async {
    final query = status == null ? '' : '?status=$status';
    final body = await _json(() => _req('GET', '/api/v1/partner/disputes$query'));
    return [
      for (final j in body as List<dynamic>)
        PartnerDisputeItem(
          id: (j as Map<String, dynamic>)['id'] as String,
          bookingId: j['bookingId'] as String,
          orderNumber: (j['orderNumber'] as String?) ?? '',
          serviceTitle: (j['serviceTitle'] as String?) ?? '',
          slot: j['slot'] == null ? null : _wall(j['slot'] as String),
          reason: (j['reason'] as String?) ?? 'other',
          description: (j['description'] as String?) ?? '',
          status: _disputeStatus(j['status'] as String?),
          resolution: j['resolution'] as String?,
          createdAt: _wall(j['createdAt'] as String),
          resolvedAt: j['resolvedAt'] == null ? null : _wall(j['resolvedAt'] as String),
        ),
    ];
  }

  static ThreadPhoto _threadPhoto(Map<String, dynamic> j) => ThreadPhoto(
        id: j['id'] as String,
        contentType: (j['contentType'] as String?) ?? '',
        sizeBytes: ((j['sizeBytes'] as num?) ?? 0).toInt(),
        status: (j['status'] as String?) ?? '',
        createdAt: _wall(j['createdAt'] as String),
      );

  static ThreadMessage _threadMessage(Map<String, dynamic> j) => ThreadMessage(
        id: j['id'] as String,
        authorRole: (j['authorRole'] as String?) ?? '',
        body: (j['body'] as String?) ?? '',
        photos: [for (final p in (j['photos'] as List<dynamic>? ?? const [])) _threadPhoto(p as Map<String, dynamic>)],
        createdAt: _wall(j['createdAt'] as String),
      );

  @override
  Future<List<ThreadMessage>> partnerDisputeMessages(String bookingId, String disputeId) async {
    final body = await _json(() => _req('GET', '/api/v1/partner/booking-requests/$bookingId/disputes/$disputeId/messages'));
    return [for (final j in body as List<dynamic>) _threadMessage(j as Map<String, dynamic>)];
  }

  @override
  Future<({ThreadMessage message, bool created})> partnerPostDisputeMessage(String bookingId, String disputeId,
      {required String id, required String body, List<String> photoIds = const []}) async {
    final res = await send(() => _req('POST', '/api/v1/partner/booking-requests/$bookingId/disputes/$disputeId/messages')
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({'id': id, 'body': body, 'photoIds': photoIds})).timeout(timeout);
    if (res.statusCode == 200 || res.statusCode == 201) {
      return (message: _threadMessage(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>), created: res.statusCode == 201);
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
      // not a problem body: keep the status-based code
    }
    throw OrdersApiException(res.statusCode, code, cid);
  }

  @override
  Future<ThreadPhotoUploadTicket> partnerReserveDisputePhoto(String bookingId, String disputeId, {required String contentType, required int sizeBytes}) async {
    final j = await _json(() => _req('POST', '/api/v1/partner/booking-requests/$bookingId/disputes/$disputeId/photos')
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({'contentType': contentType, 'sizeBytes': sizeBytes}), ok: const {201}) as Map<String, dynamic>;
    return ThreadPhotoUploadTicket(
      photo: _threadPhoto(j['photo'] as Map<String, dynamic>),
      uploadUrl: j['uploadUrl'] as String,
      expiresAt: _wall(j['expiresAt'] as String),
    );
  }

  @override
  Future<ThreadPhoto> partnerConfirmDisputePhoto(String bookingId, String disputeId, String photoId) async {
    final j = await _json(() => _req('POST', '/api/v1/partner/booking-requests/$bookingId/disputes/$disputeId/photos/$photoId/confirm')) as Map<String, dynamic>;
    return _threadPhoto(j);
  }

  @override
  Future<String> partnerDisputePhotoUrl(String bookingId, String disputeId, String photoId) async {
    final j = await _json(() => _req('GET', '/api/v1/partner/booking-requests/$bookingId/disputes/$disputeId/photos/$photoId/view')) as Map<String, dynamic>;
    return j['url'] as String;
  }

  @override
  Future<TeamStats> teamStats(DateTime from, DateTime to) async {
    String d(DateTime v) => '${v.year.toString().padLeft(4, '0')}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}';
    final j = await _json(() => _req('GET', '/api/v1/partner/team-stats?from=${d(from)}&to=${d(to)}')) as Map<String, dynamic>;
    return TeamStats(
      activeEmployees: (j['activeEmployees'] as num).toInt(),
      completedOrders: (j['completedOrders'] as num).toInt(),
      revenueTenge: (j['revenueTenge'] as num).toInt(),
      ratingAvg: (j['ratingAvg'] as num?)?.toDouble(),
      dailyCompleted: [for (final v in (j['dailyCompleted'] as List)) (v as num).toInt()],
      employees: [
        for (final e in (j['employees'] as List).cast<Map<String, dynamic>>())
          TeamEmployeeStats(id: e['id'] as String, completed: (e['completed'] as num).toInt(), published: (e['published'] as num).toInt(), rating: (e['rating'] as num?)?.toDouble()),
      ],
      busy: (j['busy'] as num).toInt(),
      free: (j['free'] as num).toInt(),
      inactive: (j['inactive'] as num).toInt(),
    );
  }

  @override
  Future<PartnerFinance> financeSummary() async {
    final j = await _json(() => _req('GET', '/api/v1/partner/finance/summary')) as Map<String, dynamic>;
    int amount(String key) => (j[key] as num?)?.toInt() ?? 0;
    return PartnerFinance(
      currency: (j['currency'] as String?) ?? 'KZT',
      todayAverageTenge: j['todayAverageTenge'] as int?,
      todayRevenueTenge: amount('todayRevenueTenge'),
      totalPayableTenge: amount('totalPayableTenge'),
      succeededPayments: amount('succeededPayments'),
      refundedTenge: amount('refundedTenge'),
    );
  }

  @override
  Future<Feed> notifications() async => Feed.fromJson(await _json(() => _req('GET', '/api/v1/partner/notifications')) as Map<String, dynamic>);

  @override
  Future<void> markNotificationsRead() async {
    final res = await send(() => _req('POST', '/api/v1/partner/notifications/read')).timeout(timeout);
    if (res.statusCode != 204 && res.statusCode != 200) throw OrdersApiException(res.statusCode, 'http_${res.statusCode}');
  }

  @override
  Future<List<OrderEstimate>> estimates(String id) async {
    final body = await _json(() => _req('GET', '/api/v1/partner/booking-requests/$id/estimates'));
    return [
      for (final j in body as List<dynamic>)
        OrderEstimate(
          id: (j as Map<String, dynamic>)['id'] as String,
          extra: j['kind'] == 'extra',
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
            for (final l in (j['lines'] as List<dynamic>? ?? const []))
              EstimateLine(
                id: (l as Map<String, dynamic>)['id'] as String,
                kind: (l['kind'] as String?) ?? 'service',
                title: (l['title'] as String?) ?? '',
                qty: ((l['qty'] as num?) ?? 1).toInt(),
                unit: (l['unit'] as String?) ?? '',
                unitPriceTenge: ((l['unitPriceTenge'] as num?) ?? 0).toInt(),
                lineTotalTenge: ((l['lineTotalTenge'] as num?) ?? 0).toInt(),
                position: ((l['position'] as num?) ?? 0).toInt(),
              ),
          ]..sort((a, b) => a.position.compareTo(b.position)),
          createdAt: j['createdAt'] == null ? null : _wall(j['createdAt'] as String),
          decidedAt: j['decidedAt'] == null ? null : _wall(j['decidedAt'] as String),
        ),
    ];
  }

  @override
  Future<List<OrderSlot>> slots(String serviceId, DateTime day) async {
    String p(int n) => n.toString().padLeft(2, '0');
    final d = '${day.year.toString().padLeft(4, '0')}-${p(day.month)}-${p(day.day)}';
    final body = await _json(() => _req('GET', '/api/v1/services/$serviceId/slots?date=$d'));
    return [
      for (final j in body as List<dynamic>)
        OrderSlot(start: (j as Map<String, dynamic>)['start'] as String, at: _wall(j['start'] as String), available: j['available'] as bool),
    ];
  }

  @override
  Future<Order> reschedule(String id, String slotStart, String reason) async {
    final body = await _json(() => _req('POST', '/api/v1/partner/booking-requests/$id/reschedule')
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({'slot': slotStart, 'reason': reason}));
    return _order(body as Map<String, dynamic>);
  }

  @override
  Future<List<OrderPhoto>> photos(String id) async {
    final body = await _json(() => _req('GET', '/api/v1/partner/booking-requests/$id/photos'));
    return [
      for (final j in body as List<dynamic>)
        if ((j as Map<String, dynamic>)['status'] == 'uploaded')
          OrderPhoto(id: j['id'] as String, kind: (j['kind'] as String?) ?? 'evidence', sizeBytes: ((j['sizeBytes'] as num?) ?? 0).toInt()),
    ];
  }

  @override
  Future<CallSession> requestCall(String orderId) async {
    final j = await _json(() => _req('POST', '/api/v1/partner/booking-requests/$orderId/call')) as Map<String, dynamic>;
    return CallSession(
      id: j['id'] as String,
      bookingId: j['bookingId'] as String,
      customerName: j['customerName'] as String?,
      status: j['status'] as String,
      mode: j['mode'] as String,
      expiresAt: _wall(j['expiresAt'] as String),
    );
  }

  @override
  Future<String> photoViewUrl(String id, String photoId) async {
    final j = await _json(() => _req('GET', '/api/v1/partner/booking-requests/$id/photos/$photoId/view')) as Map<String, dynamic>;
    return j['url'] as String;
  }

  static Order _order(Map<String, dynamic> j) => Order(
        id: j['id'] as String,
        status: _status(j['status'] as String),
        serviceTitle: j['serviceTitle'] as String,
        slot: _wall(j['slot'] as String),
        slotMinutes: (j['slotMinutes'] as num?)?.toInt(),
        street: (j['street'] as String?) ?? '',
        apartment: (j['apartment'] as String?) ?? '',
        note: j['note'] as String?,
        version: (j['version'] as num?)?.toInt() ?? 0,
        specialistId: j['specialistId'] as String?,
        specialistName: j['specialistName'] as String?,
        serviceId: (j['serviceId'] as String?) ?? '',
        orderNumber: (j['orderNumber'] as String?) ?? '',
        urgent: (j['urgent'] as bool?) ?? false,
        materialsNeeded: (j['materialsNeeded'] as bool?) ?? false,
        problemPhotoCount: ((j['problemPhotoCount'] as num?) ?? 0).toInt(),
        priceType: j['priceType'] as String?,
        priceFrom: (j['priceFrom'] as num?)?.toInt(),
        currency: j['currency'] as String?,
        cancelledBy: j['cancelledBy'] as String?,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        decisionDeadline: j['decisionDeadline'] == null ? null : _wall(j['decisionDeadline'] as String),
        cancelReasonCategory: j['cancelReasonCategory'] as String?,
        customerName: j['customerName'] as String?,
      );

  static OrderStatus _status(String s) => switch (s) {
        'pending' => OrderStatus.pending,
        'confirmed' => OrderStatus.confirmed,
        'declined' => OrderStatus.declined,
        'cancelled' => OrderStatus.cancelled,
        'assigned' => OrderStatus.assigned,
        'accepted' => OrderStatus.accepted,
        'en_route' => OrderStatus.enRoute,
        'arrived' => OrderStatus.arrived,
        'in_progress' => OrderStatus.inProgress,
        'completed' => OrderStatus.completed,
        _ => throw OrdersApiException(200, 'unknown_status:$s'),
      };

  static DateTime _wall(String iso) => CityTime.tryParse(iso) ?? (throw const OrdersApiException(200, 'bad_time'));
}
