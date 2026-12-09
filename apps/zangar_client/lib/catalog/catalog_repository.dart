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

abstract interface class CatalogRepository {
  Future<CatalogPage> categoryPage({
    required String language,
    String? city,
    required String query,
    String? category,
    required int page,
  });
}
