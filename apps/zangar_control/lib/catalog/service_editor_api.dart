import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

/// One attribute of a service (slot 060): a short code and its value.
class ServiceAttribute {
  const ServiceAttribute({
    required this.code,
    required this.value,
    this.sortOrder = 0,
  });
  factory ServiceAttribute.fromJson(Map<String, dynamic> j) => ServiceAttribute(
    code: j['code'] as String,
    value: j['value'] as String,
    sortOrder: (j['sortOrder'] as int?) ?? 0,
  );
  final String code;
  final String value;
  final int sortOrder;

  Map<String, dynamic> toJson() => {'code': code, 'value': value};
}

/// The editable fields of a service (slots 054 create and 055 edit). Unset booleans keep the stored value on the server.
class ServiceDraft {
  const ServiceDraft({
    required this.city,
    required this.title,
    required this.summary,
    required this.categoryId,
    required this.priceFrom,
    required this.durationMinutes,
    this.id,
    this.partnerId,
    this.titleKk,
    this.titleEn,
    this.summaryKk,
    this.summaryEn,
    this.priceType,
    this.active,
    this.featured,
    this.onlinePayment,
    this.requiresVisit,
    this.warrantyMonths,
  });

  /// Create only: client-generated key, so a retry returns the same service.
  final String? id;

  /// Required on create, omitted or equal on update.
  final String? partnerId;
  final String city;
  final String title;
  final String summary;
  final String? titleKk;
  final String? titleEn;
  final String? summaryKk;
  final String? summaryEn;
  final String categoryId;
  final int priceFrom;

  /// fixed | from | negotiable | after_diagnostics (server default: from).
  final String? priceType;
  final int durationMinutes;
  final bool? active;
  final bool? featured;
  final bool? onlinePayment;
  final bool? requiresVisit;
  final int? warrantyMonths;

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    if (partnerId != null) 'partnerId': partnerId,
    'city': city,
    'title': title,
    'summary': summary,
    if (titleKk != null) 'titleKk': titleKk,
    if (titleEn != null) 'titleEn': titleEn,
    if (summaryKk != null) 'summaryKk': summaryKk,
    if (summaryEn != null) 'summaryEn': summaryEn,
    'categoryId': categoryId,
    'priceFrom': priceFrom,
    if (priceType != null) 'priceType': priceType,
    'durationMinutes': durationMinutes,
    if (active != null) 'active': active,
    if (featured != null) 'featured': featured,
    if (onlinePayment != null) 'onlinePayment': onlinePayment,
    if (requiresVisit != null) 'requiresVisit': requiresVisit,
    if (warrantyMonths != null) 'warrantyMonths': warrantyMonths,
  };
}

/// A service as Control edits it (`GET /api/v1/control/services/{id}`).
class ServiceDetail {
  const ServiceDetail({
    required this.id,
    required this.partnerId,
    required this.partnerName,
    required this.city,
    required this.title,
    required this.summary,
    required this.priceFrom,
    required this.currency,
    required this.priceType,
    required this.durationMinutes,
    required this.active,
    required this.featured,
    required this.onlinePayment,
    required this.requiresVisit,
    required this.imageCount,
    required this.specialistCount,
    required this.attributes,
    this.titleKk,
    this.titleEn,
    this.summaryKk,
    this.summaryEn,
    this.categoryId,
    this.warrantyMonths,
    this.createdAt,
  });

  factory ServiceDetail.fromJson(Map<String, dynamic> j) => ServiceDetail(
    id: j['id'] as String,
    partnerId: j['partnerId'] as String,
    partnerName: j['partnerName'] as String,
    city: j['city'] as String,
    title: j['title'] as String,
    summary: j['summary'] as String,
    titleKk: j['titleKk'] as String?,
    titleEn: j['titleEn'] as String?,
    summaryKk: j['summaryKk'] as String?,
    summaryEn: j['summaryEn'] as String?,
    categoryId: j['categoryId'] as String?,
    priceFrom: j['priceFrom'] as int,
    currency: j['currency'] as String,
    priceType: j['priceType'] as String,
    durationMinutes: j['durationMinutes'] as int,
    active: j['active'] as bool,
    featured: j['featured'] as bool,
    onlinePayment: j['onlinePayment'] as bool,
    requiresVisit: j['requiresVisit'] as bool,
    warrantyMonths: j['warrantyMonths'] as int?,
    imageCount: j['imageCount'] as int,
    specialistCount: j['specialistCount'] as int,
    createdAt: j['createdAt'] == null
        ? null
        : DateTime.parse(j['createdAt'] as String),
    attributes: [
      for (final a in (j['attributes'] as List<dynamic>? ?? const []))
        ServiceAttribute.fromJson(a as Map<String, dynamic>),
    ],
  );

  final String id;
  final String partnerId;
  final String partnerName;
  final String city;
  final String title;
  final String summary;
  final String? titleKk;
  final String? titleEn;
  final String? summaryKk;
  final String? summaryEn;
  final String? categoryId;
  final int priceFrom;
  final String currency;
  final String priceType;
  final int durationMinutes;
  final bool active;
  final bool featured;
  final bool onlinePayment;
  final bool requiresVisit;
  final int? warrantyMonths;
  final int imageCount;
  final int specialistCount;
  final DateTime? createdAt;
  final List<ServiceAttribute> attributes;
}

abstract interface class ServiceEditorApi {
  /// Creates a service for a partner. The server answers 422 `invalid_city`/`invalid_category`, 404 `partner_not_found`.
  Future<ServiceDetail> create(ServiceDraft draft);

  Future<ServiceDetail> get(String id);

  /// Edits a service. 409 `schedule_locked` when the duration changes while future requests hold slots.
  Future<ServiceDetail> update(String id, ServiceDraft draft);

  Future<List<ServiceAttribute>> attributes(String id);

  /// Replaces the attribute set (at most 30; codes are unique `[a-z][a-z0-9_]{1,39}`).
  Future<List<ServiceAttribute>> replaceAttributes(
    String id,
    List<ServiceAttribute> items,
  );
}

class HttpServiceEditorApi implements ServiceEditorApi {
  HttpServiceEditorApi({
    required this.baseUrl,
    required this.send,
    this.timeout = const Duration(seconds: 20),
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  http.Request _req(String method, String path, [Object? body]) {
    final r = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      r.headers['Content-Type'] = 'application/json';
      r.body = jsonEncode(body);
    }
    return r;
  }

  Future<Map<String, dynamic>> _detail(
    String method,
    String path, [
    Object? body,
  ]) async {
    final out = await controlJson(send, timeout, () => _req(method, path, body));
    return out! as Map<String, dynamic>;
  }

  List<ServiceAttribute> _attributes(Object? body) => [
    for (final a in (body! as List<dynamic>).cast<Map<String, dynamic>>())
      ServiceAttribute.fromJson(a),
  ];

  @override
  Future<ServiceDetail> create(ServiceDraft draft) async => ServiceDetail.fromJson(
    await _detail('POST', '/api/v1/control/services', draft.toJson()),
  );

  @override
  Future<ServiceDetail> get(String id) async => ServiceDetail.fromJson(
    await _detail('GET', '/api/v1/control/services/$id'),
  );

  @override
  Future<ServiceDetail> update(String id, ServiceDraft draft) async =>
      ServiceDetail.fromJson(
        await _detail('PUT', '/api/v1/control/services/$id', draft.toJson()),
      );

  @override
  Future<List<ServiceAttribute>> attributes(String id) async => _attributes(
    await controlJson(
      send,
      timeout,
      () => _req('GET', '/api/v1/control/services/$id/attributes'),
    ),
  );

  @override
  Future<List<ServiceAttribute>> replaceAttributes(
    String id,
    List<ServiceAttribute> items,
  ) async => _attributes(
    await controlJson(
      send,
      timeout,
      () => _req('PUT', '/api/v1/control/services/$id/attributes', {
        'items': [for (final i in items) i.toJson()],
      }),
    ),
  );
}
