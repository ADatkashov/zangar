import 'package:flutter/foundation.dart';

/// What the Home screen shows, exactly as `GET /api/v1/me/home` returns it (see services/home-services/api/openapi.yaml).
@immutable
class HomeCity {
  const HomeCity({required this.slug, required this.name});
  final String slug;
  final String name;
}

/// Where a banner button leads. `catalog` opens the whole catalog; `category` / `service` carry the target id.
@immutable
class BannerAction {
  const BannerAction({required this.type, this.target});
  final String type;
  final String? target;
}

@immutable
class HomeBanner {
  const HomeBanner({required this.id, required this.title, required this.subtitle, required this.cta, required this.action, this.imageUrl});
  final String id;
  final String title;
  final String subtitle;
  final String cta;
  final BannerAction action;

  /// Short-lived read URL of the image in object storage; null when the banner has no stored image (the drawn artwork is shown).
  final String? imageUrl;
}

@immutable
class HomeCategory {
  const HomeCategory({required this.id, required this.title, this.icon});
  final String id;
  final String title;
  final String? icon;
}

@immutable
class PopularService {
  const PopularService({required this.id, required this.title, required this.priceFromTenge, required this.favorite, this.imageUrl, this.priceType = 'from'});
  final String id;
  final String title;
  final int priceFromTenge;
  final bool favorite;
  final String? imageUrl;

  /// How the price is read: `fixed`, `from`, `negotiable` or `after_diagnostics` (the same rule as on the service details screen).
  final String priceType;

  PopularService withFavorite(bool value) => PopularService(id: id, title: title, priceFromTenge: priceFromTenge, favorite: value, imageUrl: imageUrl, priceType: priceType);

  /// The server image URL carries a short-lived signature; its path alone identifies the picture, so the image cache keys on it.
  String? get imageCacheKey => imageUrl == null ? null : _stable(imageUrl!);
}

String _stable(String url) {
  final u = Uri.parse(url);
  return '${u.host}${u.path}';
}

@immutable
class HomeData {
  const HomeData({required this.city, required this.unread, required this.banners, required this.categories, required this.popular});
  final HomeCity city;
  final int unread;
  final List<HomeBanner> banners;
  final List<HomeCategory> categories;
  final List<PopularService> popular;

  HomeData copyWith({List<PopularService>? popular}) => HomeData(city: city, unread: unread, banners: banners, categories: categories, popular: popular ?? this.popular);

  static HomeData fromJson(Map<String, dynamic> j) {
    final c = j['city'] as Map<String, dynamic>;
    return HomeData(
      city: HomeCity(slug: c['slug'] as String, name: c['name'] as String),
      unread: (j['unreadNotifications'] as num).toInt(),
      banners: [
        for (final b in (j['banners'] as List<dynamic>).cast<Map<String, dynamic>>())
          HomeBanner(
            id: b['id'] as String,
            title: b['title'] as String,
            subtitle: b['subtitle'] as String,
            cta: b['cta'] as String,
            imageUrl: b['imageUrl'] as String?,
            action: BannerAction(type: (b['action'] as Map<String, dynamic>)['type'] as String, target: (b['action'] as Map<String, dynamic>)['target'] as String?),
          ),
      ],
      categories: [
        for (final k in (j['categories'] as List<dynamic>).cast<Map<String, dynamic>>())
          HomeCategory(id: k['id'] as String, title: k['title'] as String, icon: k['icon'] as String?),
      ],
      popular: [
        for (final p in (j['popular'] as List<dynamic>).cast<Map<String, dynamic>>())
          PopularService(
            id: p['id'] as String,
            title: p['title'] as String,
            priceFromTenge: (p['priceFrom'] as num).toInt(),
            favorite: p['favorite'] as bool,
            imageUrl: p['imageUrl'] as String?,
            priceType: (p['priceType'] as String?) ?? 'from',
          ),
      ],
    );
  }
}
