import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

class Category {
  const Category({
    required this.id,
    required this.titleRu,
    required this.titleKk,
    required this.titleEn,
    required this.sortOrder,
    required this.active,
  });
  final String id;
  final String titleRu;
  final String titleKk;
  final String titleEn;
  final int sortOrder;
  final bool active;

  String title(String lang) => switch (lang) {
    'kk' => titleKk,
    'en' => titleEn,
    _ => titleRu,
  };
}

class CatalogService {
  const CatalogService({
    required this.id,
    required this.title,
    required this.partnerName,
    required this.city,
    required this.priceFrom,
    required this.active,
    this.categoryId,
    this.featured = false,
    this.createdAt,
  });
  final String id;
  final String title;
  final String partnerName;
  final String city;
  final int priceFrom;
  final bool active;
  final String? categoryId;
  final bool featured;
  final DateTime? createdAt;
}

/// A customer who placed orders. The phone number and order content never reach Control.
class ClientRow {
  const ClientRow({
    required this.subject,
    this.displayName,
    required this.orders,
    this.lastOrderAt,
    this.firstOrderAt,
  });
  final String subject;
  final String? displayName;
  final int orders;
  final DateTime? lastOrderAt;

  /// First order ever placed (registration date is not in the service contract).
  final DateTime? firstOrderAt;
}

/// An active platform city (dictionary, read-only for Control).
class CityRow {
  const CityRow({required this.slug, required this.name});
  final String slug;
  final String name;
}

/// A city row in Control's geography dictionary (slot 097): names, visibility, geo box.
class CityAdminRow {
  const CityAdminRow({
    required this.slug,
    required this.nameRu,
    required this.nameKk,
    required this.nameEn,
    this.active = true,
    this.centerLat,
    this.centerLon,
    this.south,
    this.west,
    this.north,
    this.east,
  });
  final String slug;
  final String nameRu;
  final String nameKk;
  final String nameEn;
  final bool active;
  final double? centerLat;
  final double? centerLon;
  final double? south;
  final double? west;
  final double? north;
  final double? east;

  String name(String lang) => switch (lang) {
        'kk' => nameKk,
        'en' => nameEn,
        _ => nameRu,
      };

  bool get hasBox => south != null && west != null && north != null && east != null;
}

abstract class CatalogApi {
  Future<List<CityRow>> cities(String lang);
  Future<List<CityAdminRow>> adminCities();
  Future<CityAdminRow> saveCity(CityAdminRow city);
  Future<List<Category>> categories();
  Future<Category> saveCategory({
    String? id,
    required String titleRu,
    required String titleKk,
    required String titleEn,
    required int sortOrder,
    required bool active,
  });
  Future<List<CatalogService>> services();

  /// Returns the refreshed list.
  Future<List<CatalogService>> setServiceActive(String id, bool active);

  /// Marks the service as featured (popular list on the client Home). Returns the refreshed list.
  Future<List<CatalogService>> setServiceFeatured(String id, bool featured);
  Future<List<ClientRow>> clients();
}

typedef ClientPage = ({
  int total,
  int active,
  int recent,
  int matched,
  List<ClientRow> items,
});

abstract interface class ClientPageApi {
  Future<ClientPage> clientPage({
    required String query,
    required String activity,
    required String sort,
    required int offset,
    required int limit,
  });
}

class HttpCatalogApi implements CatalogApi, ClientPageApi {
  HttpCatalogApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.coldStart,
  });
  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Object?> _call(String method, String path, [Object? body]) =>
      controlJson(send, timeout, () {
        final r = http.Request(method, Uri.parse('$baseUrl$path'))
          ..headers['Accept'] = 'application/json';
        if (body != null) {
          r.headers['Content-Type'] = 'application/json';
          r.body = jsonEncode(body);
        }
        return r;
      });

  static Category _category(Map<String, dynamic> j) => Category(
    id: j['id'] as String,
    titleRu: j['titleRu'] as String,
    titleKk: j['titleKk'] as String,
    titleEn: j['titleEn'] as String,
    sortOrder: ((j['sortOrder'] as num?) ?? 100).toInt(),
    active: (j['active'] as bool?) ?? true,
  );

  static List<CatalogService> _services(Object? body) => [
    for (final j in (body as List<dynamic>).cast<Map<String, dynamic>>())
      CatalogService(
        id: j['id'] as String,
        title: j['title'] as String,
        partnerName: j['partnerName'] as String,
        city: j['city'] as String,
        priceFrom: (j['priceFrom'] as num).toInt(),
        active: (j['active'] as bool?) ?? true,
        categoryId: j['categoryId'] as String?,
        featured: (j['featured'] as bool?) ?? false,
        createdAt: j['createdAt'] == null ? null : HttpDisputesApi.wall(j['createdAt'] as String),
      ),
  ];

  @override
  Future<List<CityRow>> cities(String lang) async => [
        for (final j in ((await _call(
          'GET',
          '/api/v1/me/geo/cities?lang=$lang',
        )) as List<dynamic>).cast<Map<String, dynamic>>())
          CityRow(slug: j['slug'] as String, name: j['name'] as String),
      ];

  @override
  Future<List<CityAdminRow>> adminCities() async => [
        for (final j in ((await _call(
          'GET',
          '/api/v1/control/cities',
        )) as List<dynamic>).cast<Map<String, dynamic>>())
          CityAdminRow(
            slug: j['slug'] as String,
            nameRu: j['nameRu'] as String,
            nameKk: j['nameKk'] as String,
            nameEn: j['nameEn'] as String,
            active: (j['active'] as bool?) ?? true,
            centerLat: (j['centerLat'] as num?)?.toDouble(),
            centerLon: (j['centerLon'] as num?)?.toDouble(),
            south: (j['south'] as num?)?.toDouble(),
            west: (j['west'] as num?)?.toDouble(),
            north: (j['north'] as num?)?.toDouble(),
            east: (j['east'] as num?)?.toDouble(),
          ),
      ];

  static CityAdminRow _cityAdmin(Map<String, dynamic> j) => CityAdminRow(
        slug: j['slug'] as String,
        nameRu: j['nameRu'] as String,
        nameKk: j['nameKk'] as String,
        nameEn: j['nameEn'] as String,
        active: (j['active'] as bool?) ?? true,
        centerLat: (j['centerLat'] as num?)?.toDouble(),
        centerLon: (j['centerLon'] as num?)?.toDouble(),
        south: (j['south'] as num?)?.toDouble(),
        west: (j['west'] as num?)?.toDouble(),
        north: (j['north'] as num?)?.toDouble(),
        east: (j['east'] as num?)?.toDouble(),
      );

  @override
  Future<CityAdminRow> saveCity(CityAdminRow city) async {
    final r = await _call('PUT', '/api/v1/control/cities/${city.slug}', {
      'nameRu': city.nameRu.trim(),
      'nameKk': city.nameKk.trim(),
      'nameEn': city.nameEn.trim(),
      'active': city.active,
      'centerLat': city.centerLat,
      'centerLon': city.centerLon,
      'south': city.south,
      'west': city.west,
      'north': city.north,
      'east': city.east,
    });
    return _cityAdmin(r as Map<String, dynamic>);
  }

  @override
  Future<List<Category>> categories() async => [
    for (final j in ((await _call(
      'GET',
      '/api/v1/control/categories',
    )) as List<dynamic>).cast<Map<String, dynamic>>())
      _category(j),
  ];

  @override
  Future<Category> saveCategory({
    String? id,
    required String titleRu,
    required String titleKk,
    required String titleEn,
    required int sortOrder,
    required bool active,
  }) async {
    final body = {
      'titleRu': titleRu.trim(),
      'titleKk': titleKk.trim(),
      'titleEn': titleEn.trim(),
      'sortOrder': sortOrder,
      'active': active,
    };
    final r = await _call(
      id == null ? 'POST' : 'PUT',
      id == null
          ? '/api/v1/control/categories'
          : '/api/v1/control/categories/$id',
      body,
    );
    return _category(r as Map<String, dynamic>);
  }

  @override
  Future<List<CatalogService>> services() async =>
      _services(await _call('GET', '/api/v1/control/services'));

  @override
  Future<List<CatalogService>> setServiceActive(String id, bool active) async =>
      _services(
        await _call(
          'POST',
          '/api/v1/control/services/$id/${active ? 'activate' : 'deactivate'}',
        ),
      );

  @override
  Future<List<CatalogService>> setServiceFeatured(String id, bool featured) async {
    await _call('PUT', '/api/v1/control/services/$id/featured', {'featured': featured});
    return services();
  }

  @override
  Future<List<ClientRow>> clients() async => [
    for (final j in ((await _call(
      'GET',
      '/api/v1/control/clients',
    )) as List<dynamic>).cast<Map<String, dynamic>>())
      _client(j),
  ];

  ClientRow _client(Map<String, dynamic> j) => ClientRow(
    subject: j['subject'] as String,
    displayName: j['displayName'] as String?,
    orders: (j['orders'] as num).toInt(),
    lastOrderAt: j['lastOrderAt'] == null
        ? null
        : HttpDisputesApi.wall(j['lastOrderAt'] as String),
    firstOrderAt: j['firstOrderAt'] == null
        ? null
        : HttpDisputesApi.wall(j['firstOrderAt'] as String),
  );

  @override
  Future<ClientPage> clientPage({
    required String query,
    required String activity,
    required String sort,
    required int offset,
    required int limit,
  }) async {
    final path = Uri(
      path: '/api/v1/control/clients/page',
      queryParameters: {
        if (query.isNotEmpty) 'q': query,
        'activity': activity,
        'sort': sort,
        'offset': '$offset',
        'limit': '$limit',
      },
    );
    final j = await _call('GET', path.toString()) as Map<String, dynamic>;
    return (
      total: j['total'] as int,
      active: j['active'] as int,
      recent: j['recent'] as int,
      matched: j['matched'] as int,
      items: (j['items'] as List)
          .cast<Map<String, dynamic>>()
          .map(_client)
          .toList(),
    );
  }
}
