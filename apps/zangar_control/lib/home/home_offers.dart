import 'home_models.dart' show homeInstant, homeWire;

/// What the operator edits on a special offer; prices are computed by the server.
class HomeOfferInput {
  const HomeOfferInput({
    required this.serviceId,
    required this.percent,
    this.subtitleRu,
    this.subtitleKk,
    this.subtitleEn,
    required this.active,
    required this.startsAt,
    required this.endsAt,
    required this.sortOrder,
    required this.partnerAgreement,
  });

  final String serviceId;
  final int percent;
  final String? subtitleRu;
  final String? subtitleKk;
  final String? subtitleEn;
  final bool active;
  final DateTime startsAt;
  final DateTime endsAt;
  final int sortOrder;
  final String partnerAgreement;

  Map<String, Object?> toJson() => {
    'serviceId': serviceId,
    'percent': percent,
    'subtitleRu': subtitleRu,
    'subtitleKk': subtitleKk,
    'subtitleEn': subtitleEn,
    'active': active,
    'startsAt': homeWire(startsAt),
    'endsAt': homeWire(endsAt),
    'sortOrder': sortOrder,
    'partnerAgreement': partnerAgreement,
  };
}

class HomeOffer {
  const HomeOffer({
    required this.id,
    required this.input,
    required this.serviceTitle,
    required this.city,
    required this.basePrice,
    required this.discountedPrice,
    required this.currency,
    required this.priceType,
    required this.live,
  });

  factory HomeOffer.fromJson(Map<String, dynamic> j) => HomeOffer(
    id: j['id'] as String,
    input: HomeOfferInput(
      serviceId: j['serviceId'] as String,
      percent: (j['percent'] as num).toInt(),
      subtitleRu: j['subtitleRu'] as String?,
      subtitleKk: j['subtitleKk'] as String?,
      subtitleEn: j['subtitleEn'] as String?,
      active: j['active'] as bool,
      startsAt: homeInstant(j['startsAt'])!,
      endsAt: homeInstant(j['endsAt'])!,
      sortOrder: (j['sortOrder'] as num).toInt(),
      partnerAgreement: j['partnerAgreement'] as String,
    ),
    serviceTitle: j['serviceTitle'] as String,
    city: j['city'] as String,
    basePrice: (j['basePrice'] as num).toInt(),
    discountedPrice: (j['discountedPrice'] as num).toInt(),
    currency: j['currency'] as String,
    priceType: j['priceType'] as String,
    live: j['live'] as bool,
  );

  static const maxSubtitle = 120;
  static const maxAgreement = 300;
  static const minPercent = 1;
  static const maxPercent = 90;

  final String id;
  final HomeOfferInput input;
  final String serviceTitle;
  final String city;
  final int basePrice;
  final int discountedPrice;
  final String currency;
  final String priceType;

  /// The discount is applied to customer prices right now.
  final bool live;
}
