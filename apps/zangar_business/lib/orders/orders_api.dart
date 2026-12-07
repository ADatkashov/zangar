import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Sends an authenticated request (the real app passes `IdentitySession.send`: Bearer token, one refresh and retry on 401).
typedef AuthorizedSend = Future<http.Response> Function(http.BaseRequest Function() build);

abstract class OrdersApi {
  Future<List<Order>> list();
  Future<List<Specialist>> specialists();
  Future<Order> act(String id, OrderAction action);

  /// Assigns or replaces the specialist.
  Future<Order> assign(String id, String specialistId);

  /// The customer's review and reports of a (completed) order. Read-only for the partner.
  Future<OrderFeedback> feedback(String id);

  /// Photos of the order that the specialist uploaded and the server confirmed (metadata only).
  Future<List<OrderPhoto>> photos(String id);

  /// A fresh short-lived read URL of one photo. A credential: ask on every view, never store or log it.
  Future<String> photoViewUrl(String id, String photoId);
}

/// Real implementation of the partner part of the Home Services contract. The tenant is resolved by the server from the token.
class HttpOrdersApi implements OrdersApi {
  HttpOrdersApi({required this.baseUrl, required this.send, this.timeout = const Duration(seconds: 100)});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout; // Render Free may need about a minute to wake up

  Future<Object?> _json(http.BaseRequest Function() build) async {
    final res = await send(build).timeout(timeout);
    if (res.statusCode == 200) return res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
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
    return [
      for (final j in body as List<dynamic>)
        Specialist(
          id: (j as Map<String, dynamic>)['id'] as String,
          name: j['name'] as String,
          linked: (j['linked'] as bool?) ?? false,
          active: (j['active'] as bool?) ?? true,
        ),
    ];
  }

  @override
  Future<Order> act(String id, OrderAction action) async {
    final body = await _json(() => _req('POST', '/api/v1/partner/booking-requests/$id/${action.name}'));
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
          reason: ((j as Map<String, dynamic>)['reason'] as String?) ?? 'other',
          description: (j['description'] as String?) ?? '',
          status: switch (j['status']) {
            'resolved' => DisputeStatus.resolved,
            'rejected' => DisputeStatus.rejected,
            _ => DisputeStatus.open,
          },
          resolution: j['resolution'] as String?,
          createdAt: _wall(j['createdAt'] as String),
        ),
    ]);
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
  Future<String> photoViewUrl(String id, String photoId) async {
    final j = await _json(() => _req('GET', '/api/v1/partner/booking-requests/$id/photos/$photoId/view')) as Map<String, dynamic>;
    return j['url'] as String;
  }

  static Order _order(Map<String, dynamic> j) => Order(
        id: j['id'] as String,
        status: _status(j['status'] as String),
        serviceTitle: j['serviceTitle'] as String,
        slot: _wall(j['slot'] as String),
        street: (j['street'] as String?) ?? '',
        apartment: (j['apartment'] as String?) ?? '',
        note: j['note'] as String?,
        version: (j['version'] as num?)?.toInt() ?? 0,
        specialistId: j['specialistId'] as String?,
        specialistName: j['specialistName'] as String?,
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

  static final _wallRe = RegExp(r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)');

  static DateTime _wall(String iso) {
    final m = _wallRe.firstMatch(iso);
    if (m == null) throw const OrdersApiException(200, 'bad_time');
    return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), int.parse(m[4]!), int.parse(m[5]!));
  }
}
