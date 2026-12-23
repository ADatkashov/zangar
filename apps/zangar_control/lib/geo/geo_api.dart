import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';

class GeoVertex {
  const GeoVertex(this.lat, this.lon);

  factory GeoVertex.fromJson(Map<String, dynamic> j) =>
      GeoVertex((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble());

  final double lat;
  final double lon;

  Map<String, dynamic> toJson() => {'lat': lat, 'lon': lon};
}

class GeoDistrict {
  const GeoDistrict({
    required this.id,
    required this.city,
    required this.nameRu,
    required this.nameKk,
    required this.nameEn,
    required this.active,
  });

  factory GeoDistrict.fromJson(Map<String, dynamic> j) => GeoDistrict(
    id: j['id'] as String,
    city: j['city'] as String,
    nameRu: j['nameRu'] as String,
    nameKk: j['nameKk'] as String,
    nameEn: j['nameEn'] as String,
    active: j['active'] as bool,
  );

  final String id;
  final String city;
  final String nameRu;
  final String nameKk;
  final String nameEn;
  final bool active;
}

class GeoZone {
  const GeoZone({
    required this.id,
    required this.city,
    required this.name,
    required this.color,
    required this.active,
    required this.allCategories,
    required this.areaKm2,
    required this.polygon,
    required this.categoryIds,
    required this.districts,
  });

  factory GeoZone.fromJson(Map<String, dynamic> j) => GeoZone(
    id: j['id'] as String,
    city: j['city'] as String,
    name: j['name'] as String,
    color: j['color'] as String,
    active: j['active'] as bool,
    allCategories: j['allCategories'] as bool,
    areaKm2: (j['areaKm2'] as num).toDouble(),
    polygon: [
      for (final v in (j['polygon'] as List<dynamic>).cast<Map<String, dynamic>>())
        GeoVertex.fromJson(v),
    ],
    categoryIds: (j['categoryIds'] as List<dynamic>).cast<String>(),
    districts: [
      for (final d in (j['districts'] as List<dynamic>).cast<Map<String, dynamic>>())
        (
          districtId: d['districtId'] as String,
          nameRu: d['nameRu'] as String,
          partial: d['partial'] as bool,
        ),
    ],
  );

  final String id;
  final String city;
  final String name;
  final String color;
  final bool active;
  final bool allCategories;
  final double areaKm2;
  final List<GeoVertex> polygon;
  final List<String> categoryIds;
  final List<({String districtId, String nameRu, bool partial})> districts;
}

typedef GeoZonePage = ({int total, int active, int inactive, List<GeoZone> items});

typedef CoverageRow = ({
  String districtId,
  String nameRu,
  bool active,
  double coveragePercent,
  bool partialOnly,
  int services,
  int specialists,
  int companies,
  int orders,
});

typedef GeoCoverage = ({
  int districts,
  int services,
  double averageCoveragePercent,
  int specialists,
  int companies,
  int total,
  List<CoverageRow> rows,
});

abstract interface class GeoApi {
  Future<GeoZonePage> zones({
    String? city,
    String? status,
    String query = '',
    int limit = 20,
    int offset = 0,
  });

  Future<GeoZone> zone(String id);

  /// Creates (id == null) or replaces a zone. 422 codes: invalid_polygon, categories_required, invalid_district, invalid_category; 409 zone_exists.
  Future<GeoZone> saveZone(
    String? id, {
    required String city,
    required String name,
    required List<GeoVertex> polygon,
    String? color,
    bool? active,
    bool allCategories = true,
    List<String> categoryIds = const [],
    List<({String districtId, bool partial})> districts = const [],
  });

  Future<List<GeoDistrict>> districts({String? city});

  Future<GeoCoverage> coverage({
    required String city,
    int days = 30,
    String query = '',
    bool? covered,
    int limit = 50,
    int offset = 0,
  });
}

class HttpGeoApi implements GeoApi {
  HttpGeoApi({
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
    final r =
        http.Request(
            method,
            Uri.parse('$baseUrl$path').replace(queryParameters: query),
          )
          ..headers['Accept'] = 'application/json';
    if (body != null) {
      r.headers['Content-Type'] = 'application/json';
      r.body = jsonEncode(body);
    }
    return r;
  });

  @override
  Future<GeoZonePage> zones({
    String? city,
    String? status,
    String query = '',
    int limit = 20,
    int offset = 0,
  }) async {
    final j =
        (await _call(
              'GET',
              '/api/v1/control/geo/zones',
              query: {
                if (city != null) 'city': city,
                if (status != null) 'status': status,
                if (query.trim().isNotEmpty) 'q': query.trim(),
                'limit': '$limit',
                'offset': '$offset',
              },
            ))!
            as Map<String, dynamic>;
    return (
      total: j['total'] as int,
      active: j['active'] as int,
      inactive: j['inactive'] as int,
      items: [
        for (final z in (j['items'] as List<dynamic>).cast<Map<String, dynamic>>())
          GeoZone.fromJson(z),
      ],
    );
  }

  @override
  Future<GeoZone> zone(String id) async => GeoZone.fromJson(
    (await _call('GET', '/api/v1/control/geo/zones/$id'))!
        as Map<String, dynamic>,
  );

  @override
  Future<GeoZone> saveZone(
    String? id, {
    required String city,
    required String name,
    required List<GeoVertex> polygon,
    String? color,
    bool? active,
    bool allCategories = true,
    List<String> categoryIds = const [],
    List<({String districtId, bool partial})> districts = const [],
  }) async => GeoZone.fromJson(
    (await _call(
          id == null ? 'POST' : 'PUT',
          id == null
              ? '/api/v1/control/geo/zones'
              : '/api/v1/control/geo/zones/$id',
          body: {
            'city': city,
            'name': name,
            'polygon': [for (final v in polygon) v.toJson()],
            if (color != null) 'color': color,
            if (active != null) 'active': active,
            'allCategories': allCategories,
            'categoryIds': categoryIds,
            'districts': [
              for (final d in districts)
                {'districtId': d.districtId, 'partial': d.partial},
            ],
          },
        ))!
        as Map<String, dynamic>,
  );

  @override
  Future<List<GeoDistrict>> districts({String? city}) async => [
    for (final d
        in ((await _call(
                  'GET',
                  '/api/v1/control/geo/districts',
                  query: {if (city != null) 'city': city},
                ))!
                as List<dynamic>)
            .cast<Map<String, dynamic>>())
      GeoDistrict.fromJson(d),
  ];

  @override
  Future<GeoCoverage> coverage({
    required String city,
    int days = 30,
    String query = '',
    bool? covered,
    int limit = 50,
    int offset = 0,
  }) async {
    final j =
        (await _call(
              'GET',
              '/api/v1/control/geo/coverage',
              query: {
                'city': city,
                'days': '$days',
                if (query.trim().isNotEmpty) 'q': query.trim(),
                if (covered != null) 'covered': '$covered',
                'limit': '$limit',
                'offset': '$offset',
              },
            ))!
            as Map<String, dynamic>;
    final s = j['summary'] as Map<String, dynamic>;
    return (
      districts: s['districts'] as int,
      services: s['services'] as int,
      averageCoveragePercent: (s['averageCoveragePercent'] as num).toDouble(),
      specialists: s['specialists'] as int,
      companies: s['companies'] as int,
      total: j['total'] as int,
      rows: [
        for (final r in (j['items'] as List<dynamic>).cast<Map<String, dynamic>>())
          (
            districtId: r['districtId'] as String,
            nameRu: r['nameRu'] as String,
            active: r['active'] as bool,
            coveragePercent: (r['coveragePercent'] as num).toDouble(),
            partialOnly: r['partialOnly'] as bool,
            services: r['services'] as int,
            specialists: r['specialists'] as int,
            companies: r['companies'] as int,
            orders: r['orders'] as int,
          ),
      ],
    );
  }
}
