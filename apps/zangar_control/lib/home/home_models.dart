/// Data of the «Home screen management» section (`/api/v1/control/home/*`). Instants are UTC; null means «no bound».
library;

/// Fixed block keys of the Client Home, in the default order.
const homeSectionKeys = [
  'banners',
  'categories',
  'popular',
  'masters',
  'seasonal',
  'offers',
  'recommended',
  'recent',
  'repeat',
  'new',
];

/// Blocks whose services the operator curates by hand.
const homeCollectionSections = ['seasonal', 'recommended'];

DateTime? homeInstant(Object? raw) => raw == null ? null : DateTime.parse(raw as String).toUtc();

String? homeWire(DateTime? at) => at?.toUtc().toIso8601String();

/// True when the period is open-ended or ends after it starts.
bool homePeriodValid(DateTime? from, DateTime? to) => from == null || to == null || to.isAfter(from);

class HomeBlock {
  const HomeBlock({required this.key, required this.enabled, required this.limit, this.startsAt, this.endsAt});

  factory HomeBlock.fromJson(Map<String, dynamic> j) => HomeBlock(
    key: j['key'] as String,
    enabled: j['enabled'] as bool,
    limit: (j['limit'] as num).toInt(),
    startsAt: homeInstant(j['startsAt']),
    endsAt: homeInstant(j['endsAt']),
  );

  static const minLimit = 1;
  static const maxLimit = 20;

  final String key;
  final bool enabled;
  final int limit;
  final DateTime? startsAt;
  final DateTime? endsAt;

  HomeBlock copyWith({bool? enabled, int? limit}) =>
      HomeBlock(key: key, enabled: enabled ?? this.enabled, limit: limit ?? this.limit, startsAt: startsAt, endsAt: endsAt);

  HomeBlock withPeriod(DateTime? from, DateTime? to) =>
      HomeBlock(key: key, enabled: enabled, limit: limit, startsAt: from, endsAt: to);

  Map<String, Object?> toJson() => {
    'key': key,
    'enabled': enabled,
    'limit': limit,
    'startsAt': homeWire(startsAt),
    'endsAt': homeWire(endsAt),
  };

  @override
  bool operator ==(Object other) =>
      other is HomeBlock &&
      other.key == key &&
      other.enabled == enabled &&
      other.limit == limit &&
      other.startsAt == startsAt &&
      other.endsAt == endsAt;

  @override
  int get hashCode => Object.hash(key, enabled, limit, startsAt, endsAt);
}

class HomeLayout {
  const HomeLayout({this.city, required this.overridden, required this.blocks});

  factory HomeLayout.fromJson(Map<String, dynamic> j) => HomeLayout(
    city: j['city'] as String?,
    overridden: j['overridden'] as bool,
    blocks: [for (final b in (j['sections'] as List).cast<Map<String, dynamic>>()) HomeBlock.fromJson(b)],
  );

  final String? city;

  /// The city has its own layout.
  final bool overridden;

  /// Display order.
  final List<HomeBlock> blocks;
}

class CollectionService {
  const CollectionService({required this.id, required this.title, required this.city, required this.active});
  final String id;
  final String title;
  final String city;
  final bool active;
}

class HomeCollection {
  const HomeCollection({
    this.id = '',
    required this.section,
    this.city,
    this.titleRu,
    this.titleKk,
    this.titleEn,
    this.active = true,
    this.startsAt,
    this.endsAt,
    this.sortOrder = 100,
    this.services = const [],
  });

  factory HomeCollection.fromJson(Map<String, dynamic> j) => HomeCollection(
    id: j['id'] as String,
    section: j['section'] as String,
    city: j['city'] as String?,
    titleRu: j['titleRu'] as String?,
    titleKk: j['titleKk'] as String?,
    titleEn: j['titleEn'] as String?,
    active: j['active'] as bool,
    startsAt: homeInstant(j['startsAt']),
    endsAt: homeInstant(j['endsAt']),
    sortOrder: (j['sortOrder'] as num).toInt(),
    services: [
      for (final s in (j['services'] as List).cast<Map<String, dynamic>>())
        CollectionService(
          id: s['id'] as String,
          title: s['title'] as String,
          city: s['city'] as String,
          active: s['active'] as bool,
        ),
    ],
  );

  static const maxTitle = 60;
  static const maxServices = 50;

  /// Empty for a collection that is not saved yet.
  final String id;
  final String section;

  /// Null: every city.
  final String? city;
  final String? titleRu;
  final String? titleKk;
  final String? titleEn;
  final bool active;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int sortOrder;
  final List<CollectionService> services;

  String? title(String lang) => switch (lang) {
    'kk' => titleKk,
    'en' => titleEn,
    _ => titleRu,
  };

  Map<String, Object?> toJson() => {
    'section': section,
    'city': city,
    'titleRu': titleRu,
    'titleKk': titleKk,
    'titleEn': titleEn,
    'active': active,
    'startsAt': homeWire(startsAt),
    'endsAt': homeWire(endsAt),
    'sortOrder': sortOrder,
    'serviceIds': [for (final s in services) s.id],
  };
}
