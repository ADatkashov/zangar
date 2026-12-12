/// Wire models of the consumer Masters/Companies search tabs (Home Services API 1.30.0).
/// Names are already public on the server ("Алмат С."); ratings count published reviews only.
class CatalogMaster {
  const CatalogMaster({
    required this.id,
    required this.name,
    this.photoUrl,
    this.specialty,
    required this.verified,
    this.rating,
    required this.reviewCount,
    this.experienceYears,
    this.partnerName,
  });

  final String id;
  final String name;
  final String? photoUrl;
  final String? specialty;
  final bool verified;
  final double? rating;
  final int reviewCount;
  final int? experienceYears;
  final String? partnerName;

  factory CatalogMaster.fromJson(Map<String, dynamic> j) => CatalogMaster(
        id: j['id'] as String,
        name: j['name'] as String,
        photoUrl: j['photoUrl'] as String?,
        specialty: j['specialty'] as String?,
        verified: j['verified'] as bool,
        rating: (j['rating'] as num?)?.toDouble(),
        reviewCount: (j['reviewCount'] as num).toInt(),
        experienceYears: (j['experienceYears'] as num?)?.toInt(),
        partnerName: j['partnerName'] as String?,
      );

  String? get photoCacheKey {
    final uri = photoUrl == null ? null : Uri.tryParse(photoUrl!);
    return uri == null ? null : '${uri.host}${uri.path}';
  }
}

class MasterPage {
  const MasterPage({required this.city, required this.total, required this.items, required this.hasMore});
  final String city;
  final int total;
  final List<CatalogMaster> items;
  final bool hasMore;

  factory MasterPage.fromJson(Map<String, dynamic> j) => MasterPage(
        city: j['city'] as String,
        total: (j['total'] as num).toInt(),
        items: [for (final m in (j['items'] as List).cast<Map<String, dynamic>>()) CatalogMaster.fromJson(m)],
        hasMore: j['hasMore'] as bool,
      );
}

/// One company of the Companies search tab: a partner selling active services in the city.
class CatalogCompany {
  const CatalogCompany({
    required this.id,
    required this.name,
    required this.city,
    required this.serviceCount,
    this.rating,
    required this.reviewCount,
    this.imageUrl,
  });

  final String id;
  final String name;
  final String city;
  final int serviceCount;
  final double? rating;
  final int reviewCount;
  final String? imageUrl;

  factory CatalogCompany.fromJson(Map<String, dynamic> j) => CatalogCompany(
        id: j['id'] as String,
        name: j['name'] as String,
        city: j['city'] as String,
        serviceCount: (j['serviceCount'] as num).toInt(),
        rating: (j['rating'] as num?)?.toDouble(),
        reviewCount: (j['reviewCount'] as num).toInt(),
        imageUrl: j['imageUrl'] as String?,
      );

  String? get imageCacheKey {
    final uri = imageUrl == null ? null : Uri.tryParse(imageUrl!);
    return uri == null ? null : '${uri.host}${uri.path}';
  }
}

class CompanyPage {
  const CompanyPage({required this.city, required this.total, required this.items, required this.hasMore});
  final String city;
  final int total;
  final List<CatalogCompany> items;
  final bool hasMore;

  factory CompanyPage.fromJson(Map<String, dynamic> j) => CompanyPage(
        city: j['city'] as String,
        total: (j['total'] as num).toInt(),
        items: [for (final c in (j['items'] as List).cast<Map<String, dynamic>>()) CatalogCompany.fromJson(c)],
        hasMore: j['hasMore'] as bool,
      );
}
