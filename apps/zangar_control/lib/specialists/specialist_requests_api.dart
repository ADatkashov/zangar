import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

/// Status of a specialist connection request (slot 027).
enum RequestStatus {
  newRequest('new'),
  inReview('in_review'),
  approved('approved'),
  rejected('rejected');

  const RequestStatus(this.wire);
  final String wire;

  static RequestStatus parse(String wire) => RequestStatus.values.firstWhere(
    (s) => s.wire == wire,
    orElse: () => RequestStatus.newRequest,
  );
}

class ConnectionRequest {
  const ConnectionRequest({
    required this.id,
    required this.specialistId,
    required this.name,
    required this.partnerId,
    required this.partnerName,
    required this.status,
    required this.createdAt,
    this.phone,
    this.specialtyRu,
    this.specialtyKk,
    this.specialtyEn,
    this.city,
    this.reason,
    this.decidedAt,
  });

  factory ConnectionRequest.fromJson(Map<String, dynamic> j) =>
      ConnectionRequest(
        id: j['id'] as String,
        specialistId: j['specialistId'] as String,
        name: j['name'] as String,
        phone: j['phone'] as String?,
        specialtyRu: j['specialtyRu'] as String?,
        specialtyKk: j['specialtyKk'] as String?,
        specialtyEn: j['specialtyEn'] as String?,
        partnerId: j['partnerId'] as String,
        partnerName: j['partnerName'] as String,
        city: j['city'] as String?,
        status: RequestStatus.parse(j['status'] as String),
        reason: j['reason'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String),
        decidedAt: j['decidedAt'] == null
            ? null
            : DateTime.parse(j['decidedAt'] as String),
      );

  final String id;
  final String specialistId;
  final String name;
  final String? phone;
  final String? specialtyRu;
  final String? specialtyKk;
  final String? specialtyEn;
  final String partnerId;
  final String partnerName;
  final String? city;
  final RequestStatus status;
  final String? reason;
  final DateTime createdAt;
  final DateTime? decidedAt;

  String? specialty(String lang) => switch (lang) {
    'kk' => specialtyKk ?? specialtyRu,
    'en' => specialtyEn ?? specialtyRu,
    _ => specialtyRu,
  };
}

/// Tab counters of the queue; they ignore the search and status filter.
typedef RequestCounts = ({int created, int inReview, int approved, int rejected});

typedef ConnectionRequestPage = ({
  int total,
  RequestCounts counts,
  List<ConnectionRequest> items,
});

/// A service performed by a specialist (slot 032). [rating] is null without published reviews.
class SpecialistService {
  const SpecialistService({
    required this.offerId,
    required this.title,
    required this.specialistId,
    required this.specialistName,
    required this.specialistVerified,
    required this.reviews,
    required this.priceFrom,
    required this.currency,
    required this.durationMinutes,
    required this.active,
    this.categoryId,
    this.categoryTitleRu,
    this.categoryTitleKk,
    this.categoryTitleEn,
    this.rating,
  });

  factory SpecialistService.fromJson(Map<String, dynamic> j) =>
      SpecialistService(
        offerId: j['offerId'] as String,
        title: j['title'] as String,
        categoryId: j['categoryId'] as String?,
        categoryTitleRu: j['categoryTitleRu'] as String?,
        categoryTitleKk: j['categoryTitleKk'] as String?,
        categoryTitleEn: j['categoryTitleEn'] as String?,
        specialistId: j['specialistId'] as String,
        specialistName: j['specialistName'] as String,
        specialistVerified: j['specialistVerified'] as bool,
        rating: (j['rating'] as num?)?.toDouble(),
        reviews: j['reviews'] as int,
        priceFrom: j['priceFrom'] as int,
        currency: j['currency'] as String,
        durationMinutes: j['durationMinutes'] as int,
        active: j['status'] == 'active',
      );

  final String offerId;
  final String title;
  final String? categoryId;
  final String? categoryTitleRu;
  final String? categoryTitleKk;
  final String? categoryTitleEn;
  final String specialistId;
  final String specialistName;
  final bool specialistVerified;
  final double? rating;
  final int reviews;
  final int priceFrom;
  final String currency;
  final int durationMinutes;
  final bool active;
}

typedef SpecialistServicePage = ({int total, List<SpecialistService> items});

abstract interface class SpecialistRequestsApi {
  /// [status] null lists every status.
  Future<ConnectionRequestPage> requests({
    RequestStatus? status,
    String query = '',
    int limit = 20,
    int offset = 0,
  });

  /// Takes into review (`in_review`), approves or rejects. Reject needs a [reason]. 409 `request_decided` after a final decision.
  Future<ConnectionRequest> decide(
    String id,
    RequestStatus decision, {
    String? reason,
  });

  /// [sort] is one of title, specialist, price, duration, rating.
  Future<SpecialistServicePage> services({
    String query = '',
    String? specialistId,
    String? categoryId,
    bool? active,
    String sort = 'title',
    bool descending = false,
    int limit = 20,
    int offset = 0,
  });

  /// Links or unlinks (history kept). 422 `partner_mismatch` across partners.
  Future<void> setServiceLink(
    String specialistId,
    String offerId, {
    required bool active,
  });
}

class HttpSpecialistRequestsApi implements SpecialistRequestsApi {
  HttpSpecialistRequestsApi({
    required this.baseUrl,
    required this.send,
    this.timeout = const Duration(seconds: 20),
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Object?> _call(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) => controlJson(send, timeout, () {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final r = http.Request(method, uri)..headers['Accept'] = 'application/json';
    if (body != null) {
      r.headers['Content-Type'] = 'application/json';
      r.body = jsonEncode(body);
    }
    return r;
  });

  @override
  Future<ConnectionRequestPage> requests({
    RequestStatus? status,
    String query = '',
    int limit = 20,
    int offset = 0,
  }) async {
    final j =
        await _call(
              'GET',
              '/api/v1/control/specialist-requests',
              query: {
                if (status != null) 'status': status.wire,
                if (query.trim().isNotEmpty) 'q': query.trim(),
                'limit': '$limit',
                'offset': '$offset',
              },
            )
            as Map<String, dynamic>;
    final c = j['counts'] as Map<String, dynamic>;
    return (
      total: j['total'] as int,
      counts: (
        created: c['created'] as int,
        inReview: c['inReview'] as int,
        approved: c['approved'] as int,
        rejected: c['rejected'] as int,
      ),
      items: [
        for (final r in (j['items'] as List<dynamic>).cast<Map<String, dynamic>>())
          ConnectionRequest.fromJson(r),
      ],
    );
  }

  @override
  Future<ConnectionRequest> decide(
    String id,
    RequestStatus decision, {
    String? reason,
  }) async => ConnectionRequest.fromJson(
    await _call(
          'POST',
          '/api/v1/control/specialist-requests/$id/decision',
          body: {
            'decision': decision.wire,
            if (reason != null && reason.trim().isNotEmpty)
              'reason': reason.trim(),
          },
        )
        as Map<String, dynamic>,
  );

  @override
  Future<SpecialistServicePage> services({
    String query = '',
    String? specialistId,
    String? categoryId,
    bool? active,
    String sort = 'title',
    bool descending = false,
    int limit = 20,
    int offset = 0,
  }) async {
    final j =
        await _call(
              'GET',
              '/api/v1/control/specialist-services',
              query: {
                if (query.trim().isNotEmpty) 'q': query.trim(),
                if (specialistId != null) 'specialistId': specialistId,
                if (categoryId != null) 'categoryId': categoryId,
                if (active != null) 'status': active ? 'active' : 'inactive',
                'sort': sort,
                'descending': '$descending',
                'limit': '$limit',
                'offset': '$offset',
              },
            )
            as Map<String, dynamic>;
    return (
      total: j['total'] as int,
      items: [
        for (final r in (j['items'] as List<dynamic>).cast<Map<String, dynamic>>())
          SpecialistService.fromJson(r),
      ],
    );
  }

  @override
  Future<void> setServiceLink(
    String specialistId,
    String offerId, {
    required bool active,
  }) async {
    await _call(
      'PUT',
      '/api/v1/control/specialists/$specialistId/services/$offerId',
      body: {'active': active},
    );
  }
}
