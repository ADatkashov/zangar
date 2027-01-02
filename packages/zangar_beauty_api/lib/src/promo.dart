import 'package:zangar_design/zangar_design.dart' show CityTime;

import 'partner_api.dart';

/// A salon's promo code with its usage.
class PromoCode {
  const PromoCode({
    required this.id,
    required this.code,
    required this.kind,
    required this.value,
    required this.audience,
    required this.startsAt,
    required this.endsAt,
    required this.active,
    required this.uses,
    required this.discounted,
    this.totalLimit,
  });

  final String id;
  final String code;

  /// `fixed` (tenge) or `percent`.
  final String kind;
  final int value;

  /// `any`, `first_order` or `repeat_order`.
  final String audience;

  /// City wall clock; [endsAt] is exclusive.
  final DateTime startsAt;
  final DateTime endsAt;
  final bool active;

  /// Visits that hold or used the code.
  final int uses;

  /// Tenge taken off so far, reserved ones included.
  final int discounted;
  final int? totalLimit;

  static PromoCode fromJson(Map<String, dynamic> j) => PromoCode(
        id: j['id'] as String,
        code: j['code'] as String,
        kind: j['kind'] as String,
        value: j['value'] as int,
        audience: j['audienceRule'] as String,
        startsAt: CityTime.parse(j['startsAt'] as String),
        endsAt: CityTime.parse(j['endsAt'] as String),
        active: j['active'] == true,
        uses: j['liveRedemptions'] as int,
        discounted: (j['reservedTenge'] as int) + (j['spentTenge'] as int),
        totalLimit: j['totalLimit'] as int?,
      );
}

/// [enabled] is false while promo codes are switched off; existing codes are still listed.
class PromoCodeList {
  const PromoCodeList(this.enabled, this.items);
  final bool enabled;
  final List<PromoCode> items;

  static PromoCodeList fromJson(Map<String, dynamic> j) => PromoCodeList(
      j['enabled'] == true, [for (final i in j['items'] as List) PromoCode.fromJson(i as Map<String, dynamic>)]);
}

/// A code to create. [startsAt] and [endsAt] are city wall clock; [endsAt] is exclusive.
class PromoCodeDraft {
  const PromoCodeDraft({
    required this.code,
    required this.kind,
    required this.value,
    required this.audience,
    required this.startsAt,
    required this.endsAt,
    this.minOrder,
    this.maxDiscount,
    this.totalLimit,
    this.perUserLimit,
    this.budget,
  });

  final String code;
  final String kind;
  final int value;
  final String audience;
  final DateTime startsAt;
  final DateTime endsAt;
  final int? minOrder;
  final int? maxDiscount;
  final int? totalLimit;
  final int? perUserLimit;
  final int? budget;

  Map<String, Object?> toJson() => {
        'code': code,
        'kind': kind,
        'value': value,
        'audienceRule': audience,
        'startsAt': CityTime.toWire(startsAt),
        'endsAt': CityTime.toWire(endsAt),
        'minOrderTenge': ?minOrder,
        'maxDiscountTenge': ?maxDiscount,
        'totalLimit': ?totalLimit,
        'perUserLimit': ?perUserLimit,
        'budgetTenge': ?budget,
      };
}

/// The salon's codes on the partner API; the salon funds every discount.
extension BeautyPromoApi on BeautyApi {
  Future<PromoCodeList> promoCodes() async => PromoCodeList.fromJson(await transport.object('GET', '/partner/promo-codes'));

  Future<PromoCode> createPromoCode(PromoCodeDraft draft) async =>
      PromoCode.fromJson(await transport.object('POST', '/partner/promo-codes', body: draft.toJson()));

  Future<PromoCode> deactivatePromoCode(String id) async =>
      PromoCode.fromJson(await transport.object('POST', '/partner/promo-codes/$id/deactivate'));
}
