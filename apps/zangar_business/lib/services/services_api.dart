import 'dart:convert';

import 'package:http/http.dart' as http;

import '../orders/orders_api.dart' show AuthorizedSend;
import '../config.dart';
import 'service_lifecycle.dart';

export 'service_lifecycle.dart';

/// One offer of the company as the server returns it (`Service` in the Home Services contract).
class OfferService {
  const OfferService({
    required this.id,
    required this.title,
    required this.summary,
    required this.priceFrom,
    required this.masterName,
    required this.included,
    required this.workStart,
    required this.workEnd,
    required this.slotMinutes,
    required this.active,
    this.categoryId,
    this.imageUrl,
    this.archived = false,
    this.serviceType = ServiceType.home,
    this.visitFee = 0,
    this.moderationState = 'approved',
    this.addons = const [],
  });
  final String id;
  final String title;
  final String summary;
  final int priceFrom;
  final String masterName;
  final List<String> included;

  /// Short-lived cover URL (first available gallery image, else the legacy cover); null when there is none.
  final String? imageUrl;

  /// "HH:MM" as stored by the server.
  final String workStart;
  final String workEnd;
  final int slotMinutes;
  final bool active;
  final String? categoryId;

  /// Soft-deleted by the partner: never in the catalog, no new orders, restorable.
  final bool archived;
  final ServiceType serviceType;

  /// Visit fee in tenge (0 = none).
  final int visitFee;

  /// `pending` | `approved` | `rejected`; only approved offers are in the catalog.
  final String moderationState;
  final List<ServiceAddon> addons;

  bool get awaitsModeration => moderationState == 'pending';
  bool get rejected => moderationState == 'rejected';

  OfferService copyWith({bool? active, bool? archived, List<ServiceAddon>? addons}) => OfferService(
    id: id,
    title: title,
    summary: summary,
    priceFrom: priceFrom,
    masterName: masterName,
    included: included,
    workStart: workStart,
    workEnd: workEnd,
    slotMinutes: slotMinutes,
    active: active ?? this.active,
    categoryId: categoryId,
    imageUrl: imageUrl,
    archived: archived ?? this.archived,
    serviceType: serviceType,
    visitFee: visitFee,
    moderationState: moderationState,
    addons: addons ?? this.addons,
  );
}

/// A catalog category the owner can file an offer under.
class ServiceCategory {
  const ServiceCategory({required this.id, required this.titleRu, required this.titleKk, required this.titleEn});
  final String id;
  final String titleRu;
  final String titleKk;
  final String titleEn;
  String title(String lang) => switch (lang) { 'kk' => titleKk, 'en' => titleEn, _ => titleRu };
}

/// An active city of the server's directory (`CityListItem` in the Home Services contract).
class CityOption {
  const CityOption(this.slug, this.name);
  final String slug;
  final String name;
}

/// What the owner types in the form. Rating, reviews and city are never sent for an edit.
class OfferInput {
  const OfferInput({required this.title, required this.summary, required this.priceFrom, required this.masterName, required this.included, required this.workStart, required this.workEnd, required this.slotMinutes, this.categoryId, this.serviceType = ServiceType.home, this.visitFee = 0, this.city});
  final String title;
  final String summary;
  final int priceFrom;
  final String masterName;
  final List<String> included;
  final String workStart;
  final String workEnd;
  final int slotMinutes;
  final String? categoryId;
  final ServiceType serviceType;
  final int visitFee;

  /// City slug the owner picked for a new service, needed only when the company profile names none.
  final String? city;
}

class ServicesApiException implements Exception {
  const ServicesApiException(this.status, this.code, [this.correlationId]);
  final int status;
  final String code;
  final String? correlationId;

  /// Working hours cannot change while future requests hold slots.
  bool get scheduleLocked => status == 409 && code == 'schedule_locked';
  bool get invalidHours => status == 422 && code == 'invalid_hours';
  bool get notFound => status == 404;

  /// A new service has no city to go to; [HttpServicesApi.create] raises it before anything is sent.
  bool get cityRequired => status == 422 && code == 'city_required';

  /// The server's city directory does not know the city, or it is switched off.
  bool get invalidCity => status == 422 && code == 'invalid_city';

  /// An archived offer cannot be edited or activated until it is restored.
  bool get serviceArchived => status == 409 && code == 'service_archived';
  @override
  String toString() => 'ServicesApiException($status, $code, $correlationId)';
}

/// One gallery row of an own service as the server returns it (`PartnerGalleryImage`).
/// [url] is a short-lived read URL and null when storage is not enabled; [revision] matches
/// the upload that created the row, so a just-uploaded photo is not shown twice.
class GalleryImage {
  const GalleryImage({required this.id, this.url, this.revision, required this.order, required this.available});
  final String id;
  final String? url;
  final String? revision;
  final int order;
  final bool available;
}

/// Order counters of one own service computed by the server from stored bookings (`ServiceStats`).
/// Views/conversion do not exist server-side and are never reported.
class ServiceStats {
  const ServiceStats({required this.serviceId, required this.ordersTotal, required this.completedOrders, required this.activeOrders, required this.cancelledOrders, required this.declinedOrders});
  final String serviceId;
  final int ordersTotal;
  final int completedOrders;
  final int activeOrders;
  final int cancelledOrders;
  final int declinedOrders;
}

/// A presigned upload target for one gallery image (`ImageUpload` in the contract).
/// [uploadUrl] is a credential: never log or store it.
class GalleryUpload {
  const GalleryUpload({required this.uploadUrl, required this.revision});
  final String uploadUrl;
  final String revision;
}

abstract class ServicesApi {
  Future<List<OfferService>> list();

  /// Active catalog categories; empty when the server has none or cannot answer.
  Future<List<ServiceCategory>> categories();

  /// City slug of the company profile; null when the profile names none or cannot be read.
  Future<String?> listingCity();

  /// Active cities of the server's directory, named in [lang] (ru|kk|en).
  Future<List<CityOption>> cities(String lang);
  Future<OfferService> create(OfferInput input);
  Future<OfferService> update(String id, OfferInput input);
  Future<OfferService> setActive(String id, {required bool active});

  /// Soft delete: hides the offer and closes it for new orders; history, reviews and finances stay. Idempotent.
  Future<OfferService> archive(String id);

  /// Brings an archived offer back; it returns paused and is published again with [setActive]. Idempotent.
  Future<OfferService> restore(String id);

  /// Replaces the add-on options as a whole (max 10); 409 `service_archived` while archived.
  Future<OfferService> replaceAddons(String id, List<ServiceAddon> items);

  /// Real views/orders/revenue and the daily series for the last [days] (7, 30 or 90).
  Future<ServiceAnalytics> analytics(String serviceId, {int days = 30});

  /// Reserves one gallery image for a service the partner owns. The bytes go to
  /// [GalleryUpload.uploadUrl] with a plain HTTP PUT (no Authorization header),
  /// then [confirmGalleryUpload] appends it to the gallery.
  Future<GalleryUpload> requestGalleryUpload(String serviceId, {required String contentType, required int sizeBytes});

  /// Confirms one uploaded gallery image by its revision.
  Future<void> confirmGalleryUpload(String serviceId, {required String contentType, required int sizeBytes, required String revision});

  /// Order counters of an own service; another tenant's service is a 404 server-side.
  Future<ServiceStats> serviceStats(String serviceId);

  /// The own gallery rows in display order, including hidden ones (read side of the upload flow).
  Future<List<GalleryImage>> gallery(String serviceId);

  /// Hides one gallery image (soft; the row stays with available=false). Idempotent server-side.
  Future<void> deleteGalleryImage(String serviceId, String imageId);
}

/// Partner part of the Home Services contract (`/api/v1/partner/services`). The tenant is resolved by the server from the token.
class HttpServicesApi implements ServicesApi {
  HttpServicesApi({required this.baseUrl, required this.send, this.companyCity, this.timeout = AppConfig.requestTimeout});

  final String baseUrl;
  final AuthorizedSend send;

  /// City slug of the company profile: a new service is listed in the company's own city.
  final Future<String?> Function()? companyCity;
  final Duration timeout;

  http.Request _req(String method, String path, [Object? body]) {
    final r = http.Request(method, Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json';
    if (body != null) {
      r.headers['Content-Type'] = 'application/json';
      r.body = jsonEncode(body);
    }
    return r;
  }

  Future<Object?> _json(http.BaseRequest Function() build) async {
    final res = await send(build).timeout(timeout);
    if (res.statusCode == 200 || res.statusCode == 201) return res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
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
    throw ServicesApiException(res.statusCode, code, cid);
  }

  static Map<String, Object?> _body(OfferInput i) => {
        'title': i.title.trim(),
        'summary': i.summary.trim(),
        'priceFrom': i.priceFrom,
        'masterName': i.masterName.trim(),
        'included': i.included,
        'workStart': i.workStart,
        'workEnd': i.workEnd,
        'slotMinutes': i.slotMinutes,
        'categoryId': i.categoryId,
        'serviceType': i.serviceType.name,
        'visitFee': i.visitFee,
      };

  static OfferService _service(Map<String, dynamic> j) {
    final hours = (j['hours'] as Map<String, dynamic>?) ?? const {};
    String hhmm(Object? v, String fallback) => v is String && v.length >= 5 ? v.substring(0, 5) : fallback;
    return OfferService(
      id: j['id'] as String,
      title: j['title'] as String,
      summary: j['summary'] as String,
      priceFrom: (j['priceFrom'] as num).toInt(),
      masterName: ((j['master'] as Map<String, dynamic>?)?['name'] as String?) ?? '',
      included: [for (final x in (j['included'] as List<dynamic>? ?? const [])) x as String],
      workStart: hhmm(hours['start'], '09:00'),
      workEnd: hhmm(hours['end'], '20:00'),
      slotMinutes: (j['slotMinutes'] as num?)?.toInt() ?? 60,
      active: (j['active'] as bool?) ?? true,
      categoryId: j['categoryId'] as String?,
      imageUrl: j['imageUrl'] as String?,
      archived: (j['archived'] as bool?) ?? false,
      serviceType: ServiceType.parse(j['serviceType']),
      visitFee: (j['visitFee'] as num?)?.toInt() ?? 0,
      moderationState: (j['moderationState'] as String?) ?? 'approved',
      addons: [for (final a in (j['addons'] as List<dynamic>? ?? const []).cast<Map<String, dynamic>>()) ServiceAddon.fromJson(a)],
    );
  }

  @override
  Future<List<OfferService>> list() async {
    final body = await _json(() => _req('GET', '/api/v1/partner/services'));
    return [for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>()) _service(j)];
  }

  @override
  Future<List<ServiceCategory>> categories() async {
    final body = await _json(() => _req('GET', '/api/v1/partner/categories'));
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        ServiceCategory(id: j['id'] as String, titleRu: j['titleRu'] as String, titleKk: j['titleKk'] as String, titleEn: j['titleEn'] as String),
    ];
  }

  @override
  Future<String?> listingCity() async {
    try {
      final slug = (await companyCity?.call())?.trim();
      return slug == null || slug.isEmpty ? null : slug;
    } catch (_) {
      return null; // the profile is unreadable: the owner is asked, no city is assumed
    }
  }

  @override
  Future<List<CityOption>> cities(String lang) async {
    final body = await _json(() => _req('GET', '/api/v1/me/geo/cities?lang=$lang'));
    return [for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>()) CityOption(j['slug'] as String, j['name'] as String)];
  }

  @override
  Future<OfferService> create(OfferInput input) async {
    final city = input.city ?? await listingCity();
    if (city == null) throw const ServicesApiException(422, 'city_required');
    final body = await _json(() => _req('POST', '/api/v1/partner/services', {..._body(input), 'city': city}));
    return _service(body as Map<String, dynamic>);
  }

  @override
  Future<OfferService> update(String id, OfferInput input) async {
    final body = await _json(() => _req('PUT', '/api/v1/partner/services/$id', _body(input)));
    return _service(body as Map<String, dynamic>);
  }

  @override
  Future<OfferService> setActive(String id, {required bool active}) async {
    final body = await _json(() => _req('POST', '/api/v1/partner/services/$id/${active ? 'activate' : 'deactivate'}'));
    return _service(body as Map<String, dynamic>);
  }

  @override
  Future<OfferService> archive(String id) async => _service(await _json(() => _req('POST', '/api/v1/partner/services/$id/archive')) as Map<String, dynamic>);

  @override
  Future<OfferService> restore(String id) async => _service(await _json(() => _req('POST', '/api/v1/partner/services/$id/restore')) as Map<String, dynamic>);

  @override
  Future<OfferService> replaceAddons(String id, List<ServiceAddon> items) async =>
      _service(await _json(() => _req('PUT', '/api/v1/partner/services/$id/addons', {'items': [for (final a in items) a.toJson()]})) as Map<String, dynamic>);

  @override
  Future<ServiceAnalytics> analytics(String serviceId, {int days = 30}) async =>
      ServiceAnalytics.fromJson(await _json(() => _req('GET', '/api/v1/partner/services/$serviceId/analytics?days=$days')) as Map<String, dynamic>);

  @override
  Future<GalleryUpload> requestGalleryUpload(String serviceId, {required String contentType, required int sizeBytes}) async {
    final body = await _json(() => _req('POST', '/api/v1/partner/services/$serviceId/gallery', {'contentType': contentType, 'sizeBytes': sizeBytes})) as Map<String, dynamic>;
    return GalleryUpload(uploadUrl: body['uploadUrl'] as String, revision: body['revision'] as String);
  }

  @override
  Future<ServiceStats> serviceStats(String serviceId) async {
    final j = await _json(() => _req('GET', '/api/v1/partner/services/$serviceId/stats')) as Map<String, dynamic>;
    return ServiceStats(
      serviceId: j['serviceId'] as String,
      ordersTotal: (j['ordersTotal'] as num).toInt(),
      completedOrders: (j['completedOrders'] as num).toInt(),
      activeOrders: (j['activeOrders'] as num).toInt(),
      cancelledOrders: (j['cancelledOrders'] as num).toInt(),
      declinedOrders: (j['declinedOrders'] as num).toInt(),
    );
  }

  @override
  Future<List<GalleryImage>> gallery(String serviceId) async {
    final body = await _json(() => _req('GET', '/api/v1/partner/services/$serviceId/gallery'));
    return [
      for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
        GalleryImage(
          id: j['id'] as String,
          url: j['url'] as String?,
          revision: j['revision'] as String?,
          order: (j['order'] as num?)?.toInt() ?? 0,
          available: (j['available'] as bool?) ?? true,
        ),
    ];
  }

  @override
  Future<void> deleteGalleryImage(String serviceId, String imageId) async {
    final res = await send(() => _req('DELETE', '/api/v1/partner/services/$serviceId/gallery/$imageId')).timeout(timeout);
    if (res.statusCode == 204 || res.statusCode == 200) return;
    var code = 'http_${res.statusCode}';
    try {
      final p = jsonDecode(utf8.decode(res.bodyBytes));
      if (p is Map) code = (p['code'] as String?) ?? code;
    } on FormatException {
      // not a problem body: keep the status-based code
    }
    throw ServicesApiException(res.statusCode, code);
  }

  @override
  Future<void> confirmGalleryUpload(String serviceId, {required String contentType, required int sizeBytes, required String revision}) async {
    final res = await send(() => _req('POST', '/api/v1/partner/services/$serviceId/gallery/confirm', {'contentType': contentType, 'sizeBytes': sizeBytes, 'revision': revision})).timeout(timeout);
    if (res.statusCode == 204 || res.statusCode == 200) return;
    var code = 'http_${res.statusCode}';
    try {
      final p = jsonDecode(utf8.decode(res.bodyBytes));
      if (p is Map) code = (p['code'] as String?) ?? code;
    } on FormatException {
      // not a problem body: keep the status-based code
    }
    throw ServicesApiException(res.statusCode, code);
  }
}
