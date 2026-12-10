import 'package:flutter/foundation.dart';

/// What `GET /api/v1/me/catalog/services/{id}` returns (see services/home-services/api/openapi.yaml). Nothing here is invented on the phone.
enum PriceType {
  fixed,
  from,
  negotiable,
  afterDiagnostics;

  static PriceType parse(String? v) => switch (v) {
        'fixed' => fixed,
        'negotiable' => negotiable,
        'after_diagnostics' => afterDiagnostics,
        _ => from,
      };

  /// The server's wire value, also carried into the booking flow so its review shows the same price wording.
  String get wire => switch (this) {
        fixed => 'fixed',
        from => 'from',
        negotiable => 'negotiable',
        afterDiagnostics => 'after_diagnostics',
      };
}

enum BenefitType { warranty, flexibleTime, transparentPrice }

@immutable
class ServicePrice {
  const ServicePrice({required this.type, required this.amount, required this.currency});

  final PriceType type;

  /// Whole currency units (never a floating point); null when the price is negotiable or set after diagnostics.
  final int? amount;
  final String currency;
}

@immutable
class ServiceBenefit {
  const ServiceBenefit(this.type, {this.months});
  final BenefitType type;
  final int? months;
}

@immutable
class GalleryImage {
  const GalleryImage({required this.id, required this.order, required this.revision, required this.available, this.url});
  final String id;
  final int order;
  final String revision;
  final bool available;

  /// Short-lived read URL; the path alone identifies the picture, so the image cache keys on it.
  final String? url;

  String? get cacheKey {
    final uri = url == null ? null : Uri.tryParse(url!);
    return uri == null ? null : '${uri.host}${uri.path}';
  }
}

@immutable
class IncludedWork {
  const IncludedWork({required this.id, required this.title});
  final String id;
  final String title;
}

@immutable
class RecommendedMaster {
  const RecommendedMaster({
    required this.id,
    required this.name,
    required this.reviewCount,
    required this.verified,
    required this.available,
    this.photoUrl,
    this.specialty,
    this.experienceYears,
    this.rating,
  });
  final String id;
  final String name;
  final String? photoUrl;
  final String? specialty;
  final int? experienceYears;
  final double? rating;
  final int reviewCount;
  final bool verified;
  final bool available;

  String? get photoCacheKey {
    final uri = photoUrl == null ? null : Uri.tryParse(photoUrl!);
    return uri == null ? null : '${uri.host}${uri.path}';
  }
}

ServiceBenefit? _benefit(Map<String, dynamic> b) => switch (b['type']) {
      'warranty' => ServiceBenefit(BenefitType.warranty, months: (b['months'] as num?)?.toInt()),
      'flexible_time' => const ServiceBenefit(BenefitType.flexibleTime),
      'transparent_price' => const ServiceBenefit(BenefitType.transparentPrice),
      _ => null, // an unknown condition from a newer server is not shown rather than guessed
    };

@immutable
class ServiceDetails {
  const ServiceDetails({
    required this.id,
    required this.title,
    required this.description,
    required this.citySlug,
    required this.gallery,
    required this.reviewCount,
    required this.price,
    required this.benefits,
    required this.included,
    required this.favorite,
    required this.orderAvailable,
    this.categoryTitle,
    this.rating,
    this.master,
  });

  final String id;
  final String title;
  final String description;
  final String? categoryTitle;
  final String citySlug;
  final List<GalleryImage> gallery;
  final double? rating;
  final int reviewCount;
  final ServicePrice price;
  final List<ServiceBenefit> benefits;
  final List<IncludedWork> included;
  final RecommendedMaster? master;
  final bool favorite;
  final bool orderAvailable;

  ServiceDetails withFavorite(bool value) => ServiceDetails(
        id: id,
        title: title,
        description: description,
        categoryTitle: categoryTitle,
        citySlug: citySlug,
        gallery: gallery,
        rating: rating,
        reviewCount: reviewCount,
        price: price,
        benefits: benefits,
        included: included,
        master: master,
        favorite: value,
        orderAvailable: orderAvailable,
      );

  static ServiceDetails fromJson(Map<String, dynamic> j) {
    final price = j['price'] as Map<String, dynamic>;
    final master = j['specialist'] as Map<String, dynamic>?;
    return ServiceDetails(
      id: j['id'] as String,
      title: j['title'] as String,
      description: (j['description'] as String?) ?? '',
      categoryTitle: (j['category'] as Map<String, dynamic>?)?['title'] as String?,
      citySlug: (j['city'] as Map<String, dynamic>)['slug'] as String,
      gallery: [
        for (final g in (j['gallery'] as List<dynamic>).cast<Map<String, dynamic>>())
          GalleryImage(id: g['id'] as String, order: (g['order'] as num).toInt(), revision: (g['revision'] as String?) ?? '', available: g['available'] as bool, url: g['url'] as String?),
      ],
      rating: (j['rating'] as num?)?.toDouble(),
      reviewCount: (j['reviewCount'] as num).toInt(),
      price: ServicePrice(type: PriceType.parse(price['type'] as String?), amount: (price['amount'] as num?)?.toInt(), currency: (price['currency'] as String?) ?? 'KZT'),
      benefits: [
        for (final b in (j['benefits'] as List<dynamic>).cast<Map<String, dynamic>>())
          ?_benefit(b),
      ],
      included: [for (final w in (j['included'] as List<dynamic>).cast<Map<String, dynamic>>()) IncludedWork(id: w['id'] as String, title: w['title'] as String)],
      master: master == null
          ? null
          : RecommendedMaster(
              id: master['id'] as String,
              name: master['name'] as String,
              photoUrl: master['photoUrl'] as String?,
              specialty: master['specialty'] as String?,
              experienceYears: (master['experienceYears'] as num?)?.toInt(),
              rating: (master['rating'] as num?)?.toDouble(),
              reviewCount: (master['reviewCount'] as num).toInt(),
              verified: master['verified'] as bool,
              available: master['available'] as bool,
            ),
      favorite: j['favorite'] as bool,
      orderAvailable: (j['order'] as Map<String, dynamic>)['available'] as bool,
    );
  }
}
