class CatalogFilter {
  const CatalogFilter(this.id, this.title);

  final String id;
  final String title;
}

class CatalogCategory {
  const CatalogCategory({
    required this.id,
    required this.title,
    required this.description,
    this.icon,
    this.imageUrl,
    this.rating,
    required this.reviewCount,
  });

  final String id;
  final String title;
  final String description;
  final String? icon;
  final String? imageUrl;
  final double? rating;
  final int reviewCount;

  String? get imageCacheKey {
    final uri = imageUrl == null ? null : Uri.tryParse(imageUrl!);
    return uri == null ? null : '${uri.host}${uri.path}';
  }
}

class CatalogPage {
  const CatalogPage({
    required this.city,
    required this.filters,
    required this.items,
    required this.hasMore,
  });

  final String city;
  final List<CatalogFilter> filters;
  final List<CatalogCategory> items;
  final bool hasMore;

  factory CatalogPage.fromJson(Map<String, dynamic> json) => CatalogPage(
    city: json['city'] as String,
    filters: [
      for (final item in (json['filters'] as List).cast<Map<String, dynamic>>())
        CatalogFilter(item['id'] as String, item['title'] as String),
    ],
    items: [
      for (final item in (json['items'] as List).cast<Map<String, dynamic>>())
        CatalogCategory(
          id: item['id'] as String,
          title: item['title'] as String,
          description: item['description'] as String,
          icon: item['icon'] as String?,
          imageUrl: item['imageUrl'] as String?,
          rating: (item['rating'] as num?)?.toDouble(),
          reviewCount: (item['reviewCount'] as num).toInt(),
        ),
    ],
    hasMore: json['hasMore'] as bool,
  );
}

/// One concrete service inside a category, as `GET /api/v1/me/catalog/services` returns it.
class CatalogService {
  const CatalogService({
    required this.id,
    required this.title,
    required this.description,
    this.categoryId,
    required this.priceFromTenge,
    this.priceType = 'from',
    this.imageUrl,
    this.rating,
    this.reviewCount = 0,
    this.favorite = false,
  });

  final String id;
  final String title;
  final String description;
  final String? categoryId;
  final int priceFromTenge;
  final String priceType;
  final String? imageUrl;
  final double? rating;
  final int reviewCount;
  final bool favorite;

  CatalogService withFavorite(bool value) => CatalogService(
    id: id,
    title: title,
    description: description,
    categoryId: categoryId,
    priceFromTenge: priceFromTenge,
    priceType: priceType,
    imageUrl: imageUrl,
    rating: rating,
    reviewCount: reviewCount,
    favorite: value,
  );

  /// The image URL carries a short-lived signature; host and path identify the picture.
  String? get imageCacheKey {
    final uri = imageUrl == null ? null : Uri.tryParse(imageUrl!);
    return uri == null ? null : '${uri.host}${uri.path}';
  }
}

class CatalogServicePage {
  const CatalogServicePage({
    required this.city,
    this.total,
    required this.items,
    required this.hasMore,
  });

  final String city;
  final int? total;
  final List<CatalogService> items;
  final bool hasMore;

  factory CatalogServicePage.fromJson(Map<String, dynamic> json) =>
      CatalogServicePage(
        city: json['city'] as String,
        total: (json['total'] as num?)?.toInt(),
        items: [
          for (final item
              in (json['items'] as List).cast<Map<String, dynamic>>())
            CatalogService(
              id: item['id'] as String,
              title: item['title'] as String,
              description: item['description'] as String,
              categoryId: item['categoryId'] as String?,
              priceFromTenge: (item['priceFrom'] as num).toInt(),
              priceType: item['priceType'] as String,
              imageUrl: item['imageUrl'] as String?,
              rating: (item['rating'] as num?)?.toDouble(),
              reviewCount: (item['reviewCount'] as num).toInt(),
              favorite: item['favorite'] as bool,
            ),
        ],
        hasMore: json['hasMore'] as bool,
      );
}

abstract interface class CatalogRepository {
  Future<CatalogPage> categoryPage({
    required String language,
    String? city,
    required String query,
    String? category,
    required int page,
  });

  /// Concrete services of [category] (or matching [query]) in the city.
  Future<CatalogServicePage> servicePage({
    required String language,
    String? city,
    required String query,
    String? category,
    required int page,
  });
}
