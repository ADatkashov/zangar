import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../catalog/catalog_repository.dart';
import '../checkout/checkout_api.dart';
import '../disputes/threads_api.dart';
import '../favorites/favorites_api.dart';
import '../search/search_api.dart';
import '../security/security_api.dart';
import '../search/search_models.dart';
import '../home/home_api.dart';
import '../orders/orders_api.dart';
import '../orders/orders_models.dart';
import '../home/home_models.dart';
import '../service_details/details_api.dart';
import '../service_details/details_models.dart';
import '../shell/address_book.dart';
import '../shell/city_api.dart';
import '../shell/notification_center.dart';
import '../payments/payments_api.dart';
import '../shell/support_center.dart';
import '../shell/user_profile.dart';
import 'models.dart';
import 'repository.dart';

/// Sends an authenticated request. The real app passes `IdentitySession.send` (Bearer token from the shared Identity SDK, one refresh
/// and retry on 401). Tests pass a function over a fake server.
typedef AuthorizedSend = Future<http.Response> Function(http.BaseRequest Function() build);

/// The server answered with an error that has no dedicated client meaning (problem body: code, message, correlationId).
class BookingApiException implements Exception {
  const BookingApiException(this.status, this.code, [this.correlationId]);
  final int status;
  final String code;
  final String? correlationId;
  @override
  String toString() => 'BookingApiException($status, $code, $correlationId)';
}

/// Real implementation of the Home Services contract (`services/home-services/api/openapi.yaml`).
/// - catalog and slots come from the server; nothing is invented on the client;
/// - the booking status is only ever what the server reports;
/// - every submit carries an Idempotency-Key that is stable for the same draft, so a retry after a timeout cannot create a second request;
/// - `409 slot_taken` becomes [SlotTaken].
class HttpBackend implements ServiceCatalog, BookingApi, AddressApi, ProfileApi, NotificationsApi, SupportApi, HomeApi, ServiceDetailsApi, CatalogRepository, CheckoutApi, OrdersApi, CitiesApi, PaymentsApi, ThreadsApi, FavoritesApi, SearchApi, SecurityApi {
  HttpBackend({
    required this.baseUrl,
    required this.send,
    this.city = 'almaty',
    this.timeout = const Duration(seconds: 100), // Render Free may need about a minute to wake up
    String Function()? newKey,
  }) : _newKey = newKey ?? _randomKey;

  final String baseUrl;
  final AuthorizedSend send;
  final String city;
  final Duration timeout;
  final String Function() _newKey;

  final Map<String, ServiceOffer> _offers = {};
  final Map<String, String> _keys = {};
  String _offset = '+05:00'; // learned from the slots answer (Asia/Almaty); never assumed once the server has spoken

  static String _randomKey() {
    final r = Random.secure();
    return 'cl-${List.generate(24, (_) => r.nextInt(16).toRadixString(16)).join()}';
  }

  Uri _u(String path, [Map<String, String>? q]) => Uri.parse('$baseUrl$path').replace(queryParameters: q);

  Future<Object?> _json(http.BaseRequest Function() build, {Set<int> ok = const {200, 201}}) async {
    final res = await send(build).timeout(timeout);
    if (ok.contains(res.statusCode)) return res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
    String code = 'http_${res.statusCode}';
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
    if (res.statusCode == 409 && code == 'slot_taken') throw const SlotTaken();
    throw BookingApiException(res.statusCode, code, cid);
  }

  http.Request _get(Uri u) => http.Request('GET', u)..headers['Accept'] = 'application/json';

  @override
  Future<CatalogPage> categoryPage({
    required String language,
    String? city,
    required String query,
    String? category,
    required int page,
  }) async {
    final uri = _u('/api/v1/me/catalog/categories', {
      'lang': language,
      'city': ?city,
      if (query.isNotEmpty) 'query': query,
      'categoryId': ?category,
      'page': '$page',
    });
    return CatalogPage.fromJson(await _json(() => _get(uri)) as Map<String, dynamic>);
  }

  @override
  Future<CatalogServicePage> servicePage({
    required String language,
    String? city,
    required String query,
    String? category,
    required int page,
  }) async {
    final uri = _u('/api/v1/me/catalog/services', {
      'lang': language,
      'city': ?city,
      if (query.isNotEmpty) 'query': query,
      'categoryId': ?category,
      'page': '$page',
    });
    return CatalogServicePage.fromJson(await _json(() => _get(uri)) as Map<String, dynamic>);
  }

  // ---- home -------------------------------------------------------------------------------------------------------

  @override
  Future<HomeData> home(String lang) async =>
      HomeData.fromJson(await _json(() => _get(_u('/api/v1/me/home', {'lang': lang}))) as Map<String, dynamic>);

  @override
  Future<void> setFavorite(String serviceId, bool favorite) async {
    await _json(() => http.Request(favorite ? 'PUT' : 'DELETE', _u('/api/v1/me/favorites/$serviceId'))..headers['Accept'] = 'application/json', ok: const {200, 204});
  }

  @override
  Future<ServiceOffer> service(String id) async {
    final o = _offer(await _json(() => _get(_u('/api/v1/services/$id'))) as Map<String, dynamic>);
    _offers[o.id] = o;
    return o;
  }

  @override
  Future<ServiceDetails> details(String id, {String? city, required String lang}) async => ServiceDetails.fromJson(
      await _json(() => _get(_u('/api/v1/me/catalog/services/$id', {'lang': lang, 'city': ?city}))) as Map<String, dynamic>);

  // ---- notifications ----------------------------------------------------------------------------------------------

  @override
  Future<NotificationFeed> notifications() async {
    final j = await _json(() => _get(_u('/api/v1/me/notifications'))) as Map<String, dynamic>;
    return NotificationFeed(
      unread: (j['unread'] as num).toInt(),
      items: [
        for (final i in (j['items'] as List<dynamic>).cast<Map<String, dynamic>>())
          AppNotification(
            id: (i['id'] as num).toInt(),
            bookingId: i['bookingId'] as String,
            serviceTitle: i['serviceTitle'] as String,
            status: AppNotification.parseStatus(i['status'] as String),
            at: _wall(i['at'] as String),
            read: i['read'] as bool,
            action: i['action'] as String?,
            orderNumber: i['orderNumber'] as String?,
            street: i['street'] as String?,
            apartment: i['apartment'] as String?,
            detail: i['detail'] as String?,
          ),
      ],
    );
  }

  @override
  Future<void> markNotificationsRead() async {
    await _json(() => http.Request('POST', _u('/api/v1/me/notifications/read'))..headers['Accept'] = 'application/json', ok: const {200, 204});
  }

  // ---- profile ----------------------------------------------------------------------------------------------------

  @override
  Future<ProfileName> getName() async {
    final j = await _json(() => _get(_u('/api/v1/me/profile'))) as Map<String, dynamic>;
    return (displayName: j['displayName'] as String?, surname: j['surname'] as String?);
  }

  @override
  Future<ProfileName> putName(String displayName, String? surname) async {
    final j = await _json(() => http.Request('PUT', _u('/api/v1/me/profile'))
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'application/json'
      ..body = jsonEncode({'displayName': displayName, if (surname != null && surname.isNotEmpty) 'surname': surname})) as Map<String, dynamic>;
    return (displayName: j['displayName'] as String?, surname: j['surname'] as String?);
  }

  // ---- support requests -------------------------------------------------------------------------------------------

  SupportRequest _support(Map<String, dynamic> j) => SupportRequest(
        id: j['id'] as String,
        category: SupportCategory.values.firstWhere((c) => c.name == j['category'], orElse: () => SupportCategory.other),
        message: j['message'] as String,
        answered: j['status'] == 'answered',
        reply: j['reply'] as String?,
        createdAt: _wall(j['createdAt'] as String),
        repliedAt: j['repliedAt'] == null ? null : _wall(j['repliedAt'] as String),
      );

  @override
  Future<List<SupportRequest>> listSupportRequests() async {
    final list = await _json(() => _get(_u('/api/v1/me/support-requests'))) as List<dynamic>;
    return [for (final j in list.cast<Map<String, dynamic>>()) _support(j)];
  }

  // ---- favourite services -------------------------------------------------------------------------------------------

  @override
  Future<List<CatalogService>> listFavorites(String lang) async {
    final list = await _json(() => _get(_u('/api/v1/me/favorites', {'lang': lang}))) as List<dynamic>;
    return [
      for (final j in list.cast<Map<String, dynamic>>())
        CatalogService(
          id: j['id'] as String,
          title: j['title'] as String,
          description: j['description'] as String,
          categoryId: j['categoryId'] as String?,
          priceFromTenge: (j['priceFrom'] as num).toInt(),
          priceType: j['priceType'] as String,
          imageUrl: j['imageUrl'] as String?,
          rating: (j['rating'] as num?)?.toDouble(),
          reviewCount: (j['reviewCount'] as num).toInt(),
          favorite: j['favorite'] as bool,
        ),
    ];
  }

  // ---- account security: own sessions and credentials (API 1.33.0) ---------------------------------------------------

  @override
  Future<List<SecuritySession>> sessions() async {
    final list = await _json(() => _get(_u('/api/v1/me/security/sessions'))) as List<dynamic>;
    return [for (final j in list.cast<Map<String, dynamic>>()) SecuritySession.fromJson(j)];
  }

  @override
  Future<void> deleteSession(String sessionId) async {
    await _json(() => http.Request('DELETE', _u('/api/v1/me/security/sessions/$sessionId'))..headers['Accept'] = 'application/json', ok: const {200, 204});
  }

  @override
  Future<void> deleteOtherSessions() async {
    await _json(() => http.Request('DELETE', _u('/api/v1/me/security/sessions'))..headers['Accept'] = 'application/json', ok: const {200, 204});
  }

  @override
  Future<List<SecurityCredential>> credentials() async {
    final list = await _json(() => _get(_u('/api/v1/me/security/credentials'))) as List<dynamic>;
    return [for (final j in list.cast<Map<String, dynamic>>()) SecurityCredential.fromJson(j)];
  }

  @override
  Future<void> deleteCredential(String credentialId) async {
    await _json(() => http.Request('DELETE', _u('/api/v1/me/security/credentials/$credentialId'))..headers['Accept'] = 'application/json', ok: const {200, 204});
  }

  // ---- full-screen search: services (with sort), masters, companies (API 1.30.0) ------------------------------------

  @override
  Future<CatalogServicePage> searchServices({required String lang, String? city, required String query, required String sort, required int page, int size = 20, int? minPrice, int? maxPrice, double? minRating}) async {
    final uri = _u('/api/v1/me/catalog/services', {
      'lang': lang,
      'city': ?city,
      if (query.isNotEmpty) 'query': query,
      'sort': sort,
      if (minPrice != null) 'minPrice': '$minPrice',
      if (maxPrice != null) 'maxPrice': '$maxPrice',
      if (minRating != null) 'minRating': '$minRating',
      'page': '$page',
      'size': '$size',
    });
    return CatalogServicePage.fromJson(await _json(() => _get(uri)) as Map<String, dynamic>);
  }

  @override
  Future<MasterPage> searchMasters({required String lang, String? city, required String query, required int page, int size = 20}) async {
    final uri = _u('/api/v1/me/catalog/masters', {
      'lang': lang,
      'city': ?city,
      if (query.isNotEmpty) 'query': query,
      'page': '$page',
      'size': '$size',
    });
    return MasterPage.fromJson(await _json(() => _get(uri)) as Map<String, dynamic>);
  }

  @override
  Future<CompanyPage> searchCompanies({String? city, required String query, required int page, int size = 20}) async {
    final uri = _u('/api/v1/me/catalog/companies', {
      'city': ?city,
      if (query.isNotEmpty) 'query': query,
      'page': '$page',
      'size': '$size',
    });
    return CompanyPage.fromJson(await _json(() => _get(uri)) as Map<String, dynamic>);
  }

  @override
  Future<SupportRequest> createSupportRequest(String id, SupportCategory category, String message, {List<String> photoIds = const []}) async {
    try {
      final j = await _json(() => http.Request('PUT', _u('/api/v1/me/support-requests/$id'))
        ..headers['Content-Type'] = 'application/json'
        ..headers['Accept'] = 'application/json'
        ..body = jsonEncode({'category': category.name, 'message': message, if (photoIds.isNotEmpty) 'photoIds': photoIds})) as Map<String, dynamic>;
      return _support(j);
    } on BookingApiException catch (e) {
      if (e.status == 422 && e.code == 'support_limit') throw const SupportLimitReached();
      rethrow;
    }
  }

  // ---- saved addresses (account data, available on every device) ----------------------------------------------------

  @override
  Future<List<SavedAddress>> listAddresses() async {
    final list = await _json(() => _get(_u('/api/v1/me/addresses'))) as List<dynamic>;
    return [for (final j in list) ?SavedAddress.fromJson(j)];
  }

  @override
  Future<void> putAddress(SavedAddress a) async {
    try {
      await _json(() => http.Request('PUT', _u('/api/v1/me/addresses/${a.id}'))
        ..headers['Content-Type'] = 'application/json'
        ..headers['Accept'] = 'application/json'
        ..body = jsonEncode({
          'label': a.label,
          'street': a.street,
          'apartment': a.apartment,
          if (a.latitude != null && a.longitude != null) ...{'latitude': a.latitude, 'longitude': a.longitude},
          if (a.entrance.isNotEmpty) 'entrance': a.entrance,
          if (a.floor.isNotEmpty) 'floor': a.floor,
          if (a.comment.isNotEmpty) 'comment': a.comment,
        }));
    } on BookingApiException catch (e) {
      if (e.status == 422 && e.code == 'address_limit') throw const AddressLimitReached();
      rethrow;
    }
  }

  @override
  Future<void> deleteAddress(String id) async {
    await _json(() => http.Request('DELETE', _u('/api/v1/me/addresses/$id'))..headers['Accept'] = 'application/json', ok: const {200, 204});
  }

  // ---- catalog -----------------------------------------------------------------------------------------------------

  @override
  Future<List<ServiceOffer>> listServices() => servicesInCity(city);

  Future<List<ServiceOffer>> servicesInCity(String city, {String? category}) async {
    final uri = _u('/api/v1/services', {'city': city, 'category': ?category});
    final body = await _json(() => _get(uri)) as List<dynamic>;
    final offers = [for (final o in body) _offer(o as Map<String, dynamic>)];
    for (final o in offers) {
      _offers[o.id] = o;
    }
    return offers;
  }

  @override
  Future<List<OfferCategory>> listCategories() async {
    final body = await _json(() => _get(_u('/api/v1/categories'))) as List<dynamic>;
    return [
      for (final j in body.cast<Map<String, dynamic>>())
        OfferCategory(id: j['id'] as String, titleRu: j['titleRu'] as String, titleKk: j['titleKk'] as String, titleEn: j['titleEn'] as String),
    ];
  }

  static ServiceOffer _offer(Map<String, dynamic> j) {
    final master = (j['master'] as Map<String, dynamic>?) ?? const {};
    final hours = j['hours'] as Map<String, dynamic>?;
    String hm(Object? t) => t == null ? '' : t.toString().substring(0, 5);
    return ServiceOffer(
      id: j['id'] as String,
      title: j['title'] as String,
      summary: (j['summary'] as String?) ?? '',
      priceFromTenge: (j['priceFrom'] as num).toInt(),
      masterName: (master['name'] as String?) ?? '',
      photoUrl: master['photoUrl'] as String?,
      rating: (master['rating'] as num?)?.toDouble(),
      reviews: (master['reviews'] as num?)?.toInt(),
      included: [for (final i in (j['included'] as List<dynamic>? ?? const [])) i as String],
      hours: hours == null ? null : '${hm(hours['start'])}–${hm(hours['end'])}',
      categoryId: j['categoryId'] as String?,
      slotMinutes: (j['slotMinutes'] as num?)?.toInt() ?? 60,
      city: j['city'] as String?,
    );
  }

  @override
  Future<List<TimeSlot>> slots(String serviceId, DateTime day) async {
    final d = '${day.year.toString().padLeft(4, '0')}-${_pad2(day.month)}-${_pad2(day.day)}';
    final body = await _json(() => _get(_u('/api/v1/services/$serviceId/slots', {'date': d}))) as List<dynamic>;
    return [
      for (final s in body)
        () {
          final start = (s as Map<String, dynamic>)['start'] as String;
          _offset = start.substring(start.length - 6);
          return TimeSlot(_wall(start), available: s['available'] as bool);
        }(),
    ];
  }

  // ---- checkout: problem photos, address search, unfinished checkout -----------------------------------------------

  static const _jsonHeaders = {'Content-Type': 'application/json', 'Accept': 'application/json'};

  @override
  Future<PhotoTicket> reservePhoto(String contentType, int sizeBytes) async {
    final j = await _json(() => http.Request('POST', _u('/api/v1/me/order-photos'))
      ..headers.addAll(_jsonHeaders)
      ..body = jsonEncode({'contentType': contentType, 'sizeBytes': sizeBytes})) as Map<String, dynamic>;
    return PhotoTicket(id: (j['photo'] as Map<String, dynamic>)['id'] as String, uploadUrl: j['uploadUrl'] as String);
  }

  @override
  Future<void> confirmPhoto(String id) async {
    await _json(() => http.Request('POST', _u('/api/v1/me/order-photos/$id/confirm'))..headers['Accept'] = 'application/json');
  }

  @override
  Future<void> deletePhoto(String id) async {
    await _json(() => http.Request('DELETE', _u('/api/v1/me/order-photos/$id'))..headers['Accept'] = 'application/json', ok: const {200, 204});
  }

  @override
  Future<String> photoUrl(String id) async {
    final j = await _json(() => _get(_u('/api/v1/me/order-photos/$id/view'))) as Map<String, dynamic>;
    return j['url'] as String;
  }

  @override
  Future<GeoCity> cityBounds(String city) async {
    final j = await _json(() => _get(_u('/api/v1/me/geo/city', {'city': city}))) as Map<String, dynamic>;
    return GeoCity(
      slug: j['city'] as String,
      centerLatitude: (j['centerLatitude'] as num).toDouble(),
      centerLongitude: (j['centerLongitude'] as num).toDouble(),
      south: (j['south'] as num).toDouble(),
      west: (j['west'] as num).toDouble(),
      north: (j['north'] as num).toDouble(),
      east: (j['east'] as num).toDouble(),
    );
  }

  static GeoPlace _place(Map<String, dynamic> j) => GeoPlace(
        label: (j['label'] as String?) ?? '',
        street: j['street'] as String,
        latitude: (j['latitude'] as num).toDouble(),
        longitude: (j['longitude'] as num).toDouble(),
      );

  @override
  Future<List<GeoPlace>> searchAddress(String query, {required String city, required String lang}) async {
    final list = await _json(() => _get(_u('/api/v1/me/geo/search', {'q': query, 'city': city, 'lang': lang}))) as List<dynamic>;
    return [for (final j in list) _place(j as Map<String, dynamic>)];
  }

  @override
  Future<GeoPlace?> reverse(double latitude, double longitude, {required String city, required String lang}) async {
    try {
      final j = await _json(() => _get(_u('/api/v1/me/geo/reverse', {'lat': '$latitude', 'lon': '$longitude', 'city': city, 'lang': lang}))) as Map<String, dynamic>;
      return _place(j);
    } on BookingApiException catch (e) {
      if (e.status == 404 && e.code == 'address_not_found') return null;
      rethrow;
    }
  }

  // ---- cities ------------------------------------------------------------------------------------------------------

  @override
  Future<List<CityOption>> cities(String lang) async {
    final list = await _json(() => _get(_u('/api/v1/me/geo/cities', {'lang': lang}))) as List<dynamic>;
    return [for (final j in list) CityOption.fromJson(j as Map<String, dynamic>)];
  }

  @override
  Future<void> setCity(String slug) async {
    await _json(() => http.Request('PUT', _u('/api/v1/me/profile/city'))
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'application/json'
      ..body = jsonEncode({'city': slug}));
  }

  // ---- payments ----------------------------------------------------------------------------------------------------

  @override
  Future<PaymentIntent?> orderPayment(String orderId) async {
    try {
      return PaymentIntent.fromJson(await _json(() => _get(_u('/api/v1/me/orders/$orderId/payment'))) as Map<String, dynamic>);
    } on BookingApiException catch (e) {
      if (e.status == 404 && e.code == 'payment_not_found') return null;
      rethrow;
    }
  }

  @override
  Future<PaymentIntent> createIntent(String orderId, String idempotencyKey) async {
    final j = await _json(
        () => http.Request('POST', _u('/api/v1/me/orders/$orderId/payment-intents'))
          ..headers['Accept'] = 'application/json'
          ..headers['Idempotency-Key'] = idempotencyKey,
        ok: const {200, 201});
    return PaymentIntent.fromJson(j as Map<String, dynamic>);
  }

  @override
  Future<PaymentIntent> confirm(String intentId, String? methodId) async {
    final j = await _json(() => http.Request('POST', _u('/api/v1/me/payments/$intentId/confirm'))
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'application/json'
      ..body = jsonEncode({'paymentMethodId': ?methodId}));
    return PaymentIntent.fromJson(j as Map<String, dynamic>);
  }

  @override
  Future<PaymentIntent> cancel(String intentId) async {
    final j = await _json(() => http.Request('POST', _u('/api/v1/me/payments/$intentId/cancel'))
      ..headers['Accept'] = 'application/json');
    return PaymentIntent.fromJson(j as Map<String, dynamic>);
  }

  @override
  Future<List<PaymentIntent>> payments() async {
    final list = await _json(() => _get(_u('/api/v1/me/payments'))) as List<dynamic>;
    return [for (final j in list) PaymentIntent.fromJson(j as Map<String, dynamic>)];
  }

  @override
  Future<List<PaymentMethod>> methods() async {
    final list = await _json(() => _get(_u('/api/v1/me/payment-methods'))) as List<dynamic>;
    return [for (final j in list) PaymentMethod.fromJson(j as Map<String, dynamic>)];
  }

  @override
  Future<PaymentMethod> createMethod(String brand, String last4) async {
    final j = await _json(() => http.Request('POST', _u('/api/v1/me/payment-methods'))
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'application/json'
      ..body = jsonEncode({'brand': brand, 'last4': last4}));
    return PaymentMethod.fromJson(j as Map<String, dynamic>);
  }

  @override
  Future<void> deleteMethod(String methodId) async {
    await _json(() => http.Request('DELETE', _u('/api/v1/me/payment-methods/$methodId'))
      ..headers['Accept'] = 'application/json', ok: const {200, 204});
  }

  @override
  Future<Map<String, Object?>?> loadDraft(String serviceId) async {
    final res = await send(() => _get(_u('/api/v1/me/order-drafts/$serviceId'))).timeout(timeout);
    if (res.statusCode == 204) return null;
    if (res.statusCode != 200) throw BookingApiException(res.statusCode, 'http_${res.statusCode}');
    final j = jsonDecode(utf8.decode(res.bodyBytes));
    return j is Map<String, dynamic> ? j : null;
  }

  @override
  Future<void> saveDraft(String serviceId, Map<String, Object?> draft) async {
    await _json(() => http.Request('PUT', _u('/api/v1/me/order-drafts/$serviceId'))
      ..headers.addAll(_jsonHeaders)
      ..body = jsonEncode(draft), ok: const {200, 204});
  }

  @override
  Future<void> deleteDraft(String serviceId) async {
    await _json(() => http.Request('DELETE', _u('/api/v1/me/order-drafts/$serviceId'))..headers['Accept'] = 'application/json', ok: const {200, 204});
  }

  // ---- booking -----------------------------------------------------------------------------------------------------

  @override
  Future<BookingRequest> submit(BookingDraft draft) async {
    final body = {
      'serviceId': draft.service.id,
      'slot': _iso(draft.slot),
      'street': draft.street.trim(),
      // The server requires an apartment value; the screen treats it as optional (private house): "-" stands for "none".
      'apartment': draft.apartment.trim().isEmpty ? '-' : draft.apartment.trim(),
      if (draft.comment.trim().isNotEmpty) 'note': draft.comment.trim(),
      if (draft.urgent) 'urgent': true,
      if (draft.materialsNeeded) 'materialsNeeded': true,
      if (draft.latitude != null && draft.longitude != null) ...{'latitude': draft.latitude, 'longitude': draft.longitude},
      if (draft.entrance.trim().isNotEmpty) 'entrance': draft.entrance.trim(),
      if (draft.floor.trim().isNotEmpty) 'floor': draft.floor.trim(),
      if (draft.addressComment.trim().isNotEmpty) 'addressComment': draft.addressComment.trim(),
      if (draft.photoIds.isNotEmpty) 'photoIds': draft.photoIds,
      // No price: the server takes it from the service, never from the client.
    };
    final sig = jsonEncode(body);
    // One checkout attempt + the exact content: a retry replays the same order, an edited order is a different request.
    final key = draft.checkoutId == null ? _keys.putIfAbsent(sig, _newKey) : 'cl-${draft.checkoutId}-${_fnv(sig)}';
    final json = await _json(() => http.Request('POST', _u('/api/v1/booking-requests'))
      ..headers['Content-Type'] = 'application/json'
      ..headers['Idempotency-Key'] = key
      ..headers['Accept'] = 'application/json'
      ..body = sig) as Map<String, dynamic>;
    return _request(json, known: draft.service);
  }

  static String _fnv(String s) {
    var h = 0x811c9dc5;
    for (final c in utf8.encode(s)) {
      h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  @override
  Future<BookingRequest> refresh(String id) async {
    final json = await _json(() => _get(_u('/api/v1/booking-requests/$id'))) as Map<String, dynamic>;
    return _request(json);
  }

  @override
  Future<List<BookingRequest>> mine() async {
    final list = await _json(() => _get(_u('/api/v1/booking-requests'))) as List<dynamic>;
    if (list.isNotEmpty && _offers.isEmpty) {
      try {
        await listServices(); // to show master/price for each request; titles come from the booking itself otherwise
      } on Object {
        // the list of requests is still useful without the catalog
      }
    }
    return [for (final j in list) await _request(j as Map<String, dynamic>)];
  }

  @override
  Future<List<PriceProposal>> prices(String id) async {
    final list = await _json(() => _get(_u('/api/v1/booking-requests/$id/estimates'))) as List<dynamic>;
    return [for (final j in list) _price(j as Map<String, dynamic>)];
  }

  @override
  Future<PriceProposal> decidePrice(String id, String priceId, {required bool approve}) async {
    final json = await _json(() => http.Request('POST', _u('/api/v1/booking-requests/$id/estimates/$priceId/${approve ? 'approve' : 'reject'}'))
      ..headers['Accept'] = 'application/json') as Map<String, dynamic>;
    return _price(json);
  }

  @override
  Future<OrderReview?> review(String id) async {
    try {
      return _review(await _json(() => _get(_u('/api/v1/booking-requests/$id/review'))) as Map<String, dynamic>);
    } on BookingApiException catch (e) {
      if (e.status == 404 && e.code == 'review_not_found') return null;
      rethrow;
    }
  }

  @override
  Future<OrderReview> submitReview(String id, {required int rating, String? comment}) async {
    final json = await _json(() => http.Request('POST', _u('/api/v1/booking-requests/$id/review'))
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'application/json'
      ..body = jsonEncode({'rating': rating, if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim()})) as Map<String, dynamic>;
    return _review(json);
  }

  @override
  Future<List<Dispute>> disputes(String id) async {
    final list = await _json(() => _get(_u('/api/v1/booking-requests/$id/disputes'))) as List<dynamic>;
    return [for (final j in list) _dispute(j as Map<String, dynamic>)];
  }

  @override
  Future<Dispute> openDispute(String id, {required DisputeReason reason, required String description}) async {
    final json = await _json(() => http.Request('POST', _u('/api/v1/booking-requests/$id/disputes'))
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'application/json'
      ..body = jsonEncode({'reason': _reasonWire(reason), 'description': description.trim()})) as Map<String, dynamic>;
    return _dispute(json);
  }

  @override
  Future<List<BookingPhoto>> photos(String id) async {
    final list = await _json(() => _get(_u('/api/v1/booking-requests/$id/photos'))) as List<dynamic>;
    return [
      for (final j in list)
        if ((j as Map<String, dynamic>)['status'] == 'uploaded')
          BookingPhoto(id: j['id'] as String, kind: (j['kind'] as String?) ?? 'evidence', sizeBytes: ((j['sizeBytes'] as num?) ?? 0).toInt()),
    ];
  }

  @override
  Future<String> photoViewUrl(String id, String photoId) async {
    final j = await _json(() => _get(_u('/api/v1/booking-requests/$id/photos/$photoId/view'))) as Map<String, dynamic>;
    return j['url'] as String;
  }

  @override
  Future<bool> completionConfirmed(String id) async {
    try {
      await _json(() => _get(_u('/api/v1/booking-requests/$id/completion')));
      return true;
    } on BookingApiException catch (e) {
      if (e.status == 404 && e.code == 'completion_not_confirmed') return false;
      rethrow;
    }
  }

  @override
  Future<void> confirmCompletion(String id) async {
    await _json(() => http.Request('POST', _u('/api/v1/booking-requests/$id/confirm-completion'))..headers['Accept'] = 'application/json');
  }

  static OrderReview _review(Map<String, dynamic> j) => OrderReview(rating: (j['rating'] as num).toInt(), comment: j['comment'] as String?);

  static String _reasonWire(DisputeReason r) => switch (r) {
        DisputeReason.price => 'price',
        DisputeReason.quality => 'quality',
        DisputeReason.noShow => 'no_show',
        DisputeReason.damage => 'damage',
        DisputeReason.other => 'other',
      };

  static Dispute _dispute(Map<String, dynamic> j) => Dispute(
        id: j['id'] as String,
        reason: DisputeReason.values.firstWhere((r) => _reasonWire(r) == j['reason'], orElse: () => DisputeReason.other),
        description: (j['description'] as String?) ?? '',
        status: switch (j['status']) {
          'resolved' => DisputeStatus.resolved,
          'rejected' => DisputeStatus.rejected,
          'cancelled' => DisputeStatus.cancelled,
          _ => DisputeStatus.open,
        },
        resolution: j['resolution'] as String?,
      );

  static PriceProposal _price(Map<String, dynamic> j) => PriceProposal(
        id: j['id'] as String,
        kind: j['kind'] == 'extra' ? PriceKind.extra : PriceKind.estimate,
        title: j['title'] as String,
        amountTenge: (j['amountTenge'] as num).toInt(),
        note: j['note'] as String?,
        status: switch (j['status']) {
          'approved' => PriceStatus.approved,
          'rejected' => PriceStatus.rejected,
          'withdrawn' => PriceStatus.withdrawn,
          _ => PriceStatus.proposed,
        },
      );

  Future<BookingRequest> _request(Map<String, dynamic> j, {ServiceOffer? known}) async {
    final serviceId = j['serviceId'] as String;
    final service = known ??
        _offers[serviceId] ??
        ServiceOffer(id: serviceId, title: (j['serviceTitle'] as String?) ?? '', summary: '', priceFromTenge: 0, masterName: '');
    final apt = (j['apartment'] as String?) ?? '';
    return BookingRequest(
      id: j['id'] as String,
      status: _status(j['status'] as String),
      draft: BookingDraft(
        service: service,
        slot: _wall(j['slot'] as String),
        street: (j['street'] as String?) ?? '',
        apartment: apt == '-' ? '' : apt,
        comment: (j['note'] as String?) ?? '',
        urgent: j['urgent'] == true,
        materialsNeeded: j['materialsNeeded'] == true,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        entrance: (j['entrance'] as String?) ?? '',
        floor: (j['floor'] as String?) ?? '',
        addressComment: (j['addressComment'] as String?) ?? '',
      ),
      orderNumber: j['orderNumber'] as String?,
      priceType: j['priceType'] as String?,
      priceFromTenge: (j['priceFrom'] as num?)?.toInt(),
      photoCount: (j['photoCount'] as num?)?.toInt() ?? 0,
      imageUrl: j['serviceImageUrl'] as String?,
    );
  }

  static BookingStatus _status(String s) => switch (s) {
        'pending' => BookingStatus.pending,
        'confirmed' => BookingStatus.confirmed,
        'declined' => BookingStatus.declined,
        'cancelled' => BookingStatus.cancelled,
        'assigned' => BookingStatus.assigned,
        'accepted' => BookingStatus.accepted,
        'en_route' => BookingStatus.enRoute,
        'arrived' => BookingStatus.arrived,
        'in_progress' => BookingStatus.inProgress,
        'completed' => BookingStatus.completed,
        _ => throw BookingApiException(200, 'unknown_status:$s'),
      };

  // ---- orders: list, history, documents, review -------------------------------------------------------------------

  @override
  Future<OrdersPage> orders({required OrdersTab tab, String? q, String? cursor, int limit = 20, required String lang}) async {
    final query = {
      'tab': tab.name,
      'limit': '$limit',
      'lang': lang,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      'cursor': ?cursor,
    };
    return OrdersPage.fromJson(await _json(() => _get(_u('/api/v1/me/orders', query))) as Map<String, dynamic>);
  }

  @override
  Future<OrderDetailData> orderDetail(String id, {required String lang}) async =>
      OrderDetailData.fromJson(await _json(() => _get(_u('/api/v1/me/orders/$id', {'lang': lang}))) as Map<String, dynamic>);

  @override
  Future<List<OrderDocument>> orderDocuments(String id) async {
    final list = await _json(() => _get(_u('/api/v1/me/orders/$id/documents'))) as List<dynamic>;
    return [for (final j in list) OrderDocument.fromJson(j as Map<String, dynamic>)];
  }

  @override
  Future<EstimateDocumentData> estimateDocument(String id, {required String lang}) async =>
      EstimateDocumentData.fromJson(await _json(() => _get(_u('/api/v1/me/orders/$id/documents/estimate', {'lang': lang}))) as Map<String, dynamic>);

  @override
  Future<void> cancelOrder(String id, {String? reason, String? category}) async {
    final r = reason?.trim();
    await _json(() => http.Request('POST', _u('/api/v1/booking-requests/$id/cancel'))
      ..headers.addAll(_jsonHeaders)
      ..body = jsonEncode({
        if (r != null && r.isNotEmpty) 'reason': r,
        if (category != null && category.isNotEmpty) 'category': category,
      }));
  }

  @override
  Future<void> rescheduleOrder(String id, DateTime slot) async {
    await _json(() => http.Request('POST', _u('/api/v1/booking-requests/$id/reschedule'))
      ..headers.addAll(_jsonHeaders)
      ..body = jsonEncode({'slot': _iso(slot)}));
  }

  @override
  Future<void> confirmOrderCompletion(String id) => confirmCompletion(id);

  @override
  Future<String> workPhotoUrl(String orderId, String photoId) => photoViewUrl(orderId, photoId);

  @override
  Future<OrderReviewData> submitOrderReview(
    String id, {
    required int rating,
    String? comment,
    required bool punctual,
    required bool quality,
    required bool tidy,
    List<String> photoIds = const [],
  }) async {
    final c = comment?.trim();
    final json = await _json(() => http.Request('POST', _u('/api/v1/booking-requests/$id/review'))
      ..headers.addAll(_jsonHeaders)
      ..body = jsonEncode({
        'rating': rating,
        if (c != null && c.isNotEmpty) 'comment': c,
        'punctual': punctual,
        'quality': quality,
        'tidy': tidy,
        if (photoIds.isNotEmpty) 'photoIds': photoIds,
      })) as Map<String, dynamic>;
    return OrderReviewData.fromJson(json);
  }

  @override
  Future<PhotoTicket> reserveReviewPhoto(String contentType, int sizeBytes) async {
    final j = await _json(() => http.Request('POST', _u('/api/v1/me/review-photos'))
      ..headers.addAll(_jsonHeaders)
      ..body = jsonEncode({'contentType': contentType, 'sizeBytes': sizeBytes})) as Map<String, dynamic>;
    return PhotoTicket(id: (j['photo'] as Map<String, dynamic>)['id'] as String, uploadUrl: j['uploadUrl'] as String);
  }

  @override
  Future<void> confirmReviewPhoto(String id) async {
    await _json(() => http.Request('POST', _u('/api/v1/me/review-photos/$id/confirm'))..headers['Accept'] = 'application/json');
  }

  @override
  Future<void> deleteReviewPhoto(String id) async {
    await _json(() => http.Request('DELETE', _u('/api/v1/me/review-photos/$id'))..headers['Accept'] = 'application/json', ok: const {200, 204});
  }

  @override
  Future<String> reviewPhotoUrl(String orderId, String photoId) async {
    final j = await _json(() => _get(_u('/api/v1/booking-requests/$orderId/review/photos/$photoId/view'))) as Map<String, dynamic>;
    return j['url'] as String;
  }

  // ---- dispute and support threads (API 1.27.0) -------------------------------------------------------------------

  String _threadBase(ThreadRef ref) => switch (ref) {
        DisputeThreadRef(:final bookingId, :final disputeId) => '/api/v1/booking-requests/$bookingId/disputes/$disputeId',
        SupportThreadRef(:final supportId) => '/api/v1/me/support-requests/$supportId',
      };

  @override
  Future<List<ThreadMessage>> threadMessages(ThreadRef ref) async {
    final list = await _json(() => _get(_u('${_threadBase(ref)}/messages'))) as List<dynamic>;
    return [for (final j in list) ThreadMessage.fromJson(j as Map<String, dynamic>)];
  }

  @override
  Future<ThreadMessage> postThreadMessage(ThreadRef ref, {required String id, required String body, List<String> photoIds = const []}) async {
    final j = await _json(() => http.Request('POST', _u('${_threadBase(ref)}/messages'))
      ..headers.addAll(_jsonHeaders)
      ..body = jsonEncode({'id': id, 'body': body, if (photoIds.isNotEmpty) 'photoIds': photoIds})) as Map<String, dynamic>;
    return ThreadMessage.fromJson(j);
  }

  @override
  Future<String> cancelDispute(String bookingId, String disputeId) async {
    final j = await _json(() => http.Request('POST', _u('/api/v1/booking-requests/$bookingId/disputes/$disputeId/cancel'))
      ..headers['Accept'] = 'application/json') as Map<String, dynamic>;
    return (j['status'] as String?) ?? 'cancelled';
  }

  @override
  Future<PhotoTicket> reserveThreadPhoto(ThreadRef ref, String contentType, int sizeBytes) async {
    final j = await _json(() => http.Request('POST', _u('${_threadBase(ref)}/photos'))
      ..headers.addAll(_jsonHeaders)
      ..body = jsonEncode({'contentType': contentType, 'sizeBytes': sizeBytes})) as Map<String, dynamic>;
    return PhotoTicket(id: (j['photo'] as Map<String, dynamic>)['id'] as String, uploadUrl: j['uploadUrl'] as String);
  }

  @override
  Future<void> confirmThreadPhoto(ThreadRef ref, String photoId) async {
    await _json(() => http.Request('POST', _u('${_threadBase(ref)}/photos/$photoId/confirm'))..headers['Accept'] = 'application/json');
  }

  @override
  Future<String> threadPhotoUrl(ThreadRef ref, String photoId) async {
    final j = await _json(() => _get(_u('${_threadBase(ref)}/photos/$photoId/view'))) as Map<String, dynamic>;
    return j['url'] as String;
  }

  // ---- time: the UI works with the Almaty wall clock; the wire carries an offset ------------------------------------

  static String _pad2(int n) => n.toString().padLeft(2, '0');

  static final _wallRe = RegExp(r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)');

  DateTime _wall(String iso) {
    final m = _wallRe.firstMatch(iso);
    if (m == null) throw BookingApiException(200, 'bad_time');
    return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), int.parse(m[4]!), int.parse(m[5]!));
  }

  String _iso(DateTime t) => '${t.year.toString().padLeft(4, '0')}-${_pad2(t.month)}-${_pad2(t.day)}T${_pad2(t.hour)}:${_pad2(t.minute)}:00$_offset';
}
