import 'package:flutter/foundation.dart';
import 'package:zangar_design/zangar_design.dart' show CityTime;

import '../search/search_models.dart' show CatalogMaster;

/// A server image URL carries a short-lived signature; its path alone identifies the picture, so the image cache keys on it.
String? imageCacheKeyOf(String? url) {
  if (url == null) return null;
  final u = Uri.tryParse(url);
  return u == null ? url : '${u.host}${u.path}';
}

/// One service card of any block.
@immutable
class HomeCard {
  const HomeCard({required this.id, required this.title, required this.priceFromTenge, required this.favorite, this.imageUrl, this.priceType = 'from', this.originalPriceTenge});
  final String id;
  final String title;
  final int priceFromTenge;
  final bool favorite;
  final String? imageUrl;

  /// How the price is read: `fixed`, `from`, `negotiable` or `after_diagnostics` (the same rule as on the service details screen).
  final String priceType;

  /// The price before a running special offer lowered [priceFromTenge]; null when no offer applies.
  final int? originalPriceTenge;

  HomeCard withFavorite(bool value) => HomeCard(id: id, title: title, priceFromTenge: priceFromTenge, favorite: value, imageUrl: imageUrl, priceType: priceType, originalPriceTenge: originalPriceTenge);

  String? get imageCacheKey => imageCacheKeyOf(imageUrl);

  static HomeCard fromJson(Map<String, dynamic> j) => HomeCard(
        id: j['id'] as String,
        title: j['title'] as String,
        priceFromTenge: (j['priceFrom'] as num).toInt(),
        favorite: j['favorite'] as bool,
        imageUrl: j['imageUrl'] as String?,
        priceType: (j['priceType'] as String?) ?? 'from',
        originalPriceTenge: (j['originalPrice'] as num?)?.toInt(),
      );
}

typedef PopularService = HomeCard;

/// A master card of the Home screen: the public master data plus whether this customer marked them.
@immutable
class HomeMaster {
  const HomeMaster({required this.master, this.favorite = false});
  final CatalogMaster master;
  final bool favorite;

  HomeMaster withFavorite(bool value) => HomeMaster(master: master, favorite: value);

  static HomeMaster fromJson(Map<String, dynamic> j) => HomeMaster(master: CatalogMaster.fromJson(j), favorite: (j['favorite'] as bool?) ?? false);
}

/// A running price cut on one service.
@immutable
class HomeOffer {
  const HomeOffer({required this.id, required this.serviceId, required this.serviceTitle, required this.percent, this.subtitle, required this.priceFromTenge, required this.originalPriceTenge, this.imageUrl});
  final String id;
  final String serviceId;
  final String serviceTitle;
  final int percent;
  final String? subtitle;
  final int priceFromTenge;
  final int originalPriceTenge;
  final String? imageUrl;

  static HomeOffer fromJson(Map<String, dynamic> j) => HomeOffer(
        id: j['id'] as String,
        serviceId: j['serviceId'] as String,
        serviceTitle: j['serviceTitle'] as String,
        percent: (j['percent'] as num).toInt(),
        subtitle: j['subtitle'] as String?,
        priceFromTenge: (j['priceFrom'] as num).toInt(),
        originalPriceTenge: (j['originalPrice'] as num).toInt(),
        imageUrl: j['imageUrl'] as String?,
      );
}

/// A completed order the customer can place again.
@immutable
class HomeRepeat {
  const HomeRepeat({required this.orderId, required this.serviceId, required this.title, required this.orderedAt, this.categoryIcon});
  final String orderId;
  final String serviceId;
  final String title;
  final DateTime orderedAt;
  final String? categoryIcon;

  static HomeRepeat fromJson(Map<String, dynamic> j) => HomeRepeat(
        orderId: j['orderId'] as String,
        serviceId: j['serviceId'] as String,
        title: j['title'] as String,
        orderedAt: CityTime.parse(j['orderedAt'] as String),
        categoryIcon: j['categoryIcon'] as String?,
      );
}

/// One page of a block opened in full.
@immutable
class HomeSectionPage {
  const HomeSectionPage({required this.items, required this.hasMore, this.title});
  final List<HomeCard> items;
  final bool hasMore;
  final String? title;

  static HomeSectionPage fromJson(Map<String, dynamic> j) => HomeSectionPage(
        items: cardList(j['items'], HomeCard.fromJson),
        hasMore: j['hasMore'] as bool,
        title: j['title'] as String?,
      );
}

/// A master with the services they perform.
@immutable
class HomeMasterProfile {
  const HomeMasterProfile({required this.master, this.experienceYears, this.partnerName, required this.services});
  final HomeMaster master;
  final int? experienceYears;
  final String? partnerName;
  final List<HomeCard> services;

  static HomeMasterProfile fromJson(Map<String, dynamic> j) => HomeMasterProfile(
        master: HomeMaster.fromJson(j['master'] as Map<String, dynamic>),
        experienceYears: (j['experienceYears'] as num?)?.toInt(),
        partnerName: j['partnerName'] as String?,
        services: cardList(j['services'], HomeCard.fromJson),
      );
}

List<T> cardList<T>(Object? raw, T Function(Map<String, dynamic>) from) => [for (final e in ((raw as List<dynamic>?) ?? const []).cast<Map<String, dynamic>>()) from(e)];
