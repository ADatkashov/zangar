import '../../disputes/models.dart' show ControlApiException;
import '../localization/loc.dart';
import '../wired/failure.dart';

/// The server's promo card (`PromoView`) as the Control card and form read it.
class PromoCard {
  PromoCard(Map<String, dynamic> j)
    : id = j['id'] as String,
      code = j['code'] as String,
      kind = j['kind'] as String,
      value = (j['value'] as num).toInt(),
      audienceRule = j['audienceRule'] as String? ?? 'any',
      serviceCode = j['serviceCode'] as String?,
      minOrderTenge = (j['minOrderTenge'] as num?)?.toInt() ?? 0,
      maxDiscountTenge = (j['maxDiscountTenge'] as num?)?.toInt(),
      startsAt = DateTime.parse(j['startsAt'] as String),
      endsAt = DateTime.parse(j['endsAt'] as String),
      totalLimit = (j['totalLimit'] as num?)?.toInt(),
      perUserLimit = (j['perUserLimit'] as num?)?.toInt() ?? 1,
      budgetTenge = (j['budgetTenge'] as num?)?.toInt(),
      reservedTenge = (j['reservedTenge'] as num?)?.toInt() ?? 0,
      spentTenge = (j['spentTenge'] as num?)?.toInt() ?? 0,
      funding = j['funding'] as String? ?? 'platform',
      stackable = j['stackable'] as bool? ?? false,
      active = j['active'] as bool? ?? false,
      used = (j['redemptions'] as num?)?.toInt() ?? 0;

  final String id, code, kind, audienceRule, funding;
  final String? serviceCode;
  final int value, minOrderTenge, perUserLimit, reservedTenge, spentTenge, used;
  final int? maxDiscountTenge, totalLimit, budgetTenge;
  final DateTime startsAt, endsAt;
  final bool stackable, active;

  /// Same rule as the server's list filter.
  String status(DateTime now) => !active
      ? 'disabled'
      : now.isBefore(startsAt)
      ? 'scheduled'
      : now.isAfter(endsAt)
      ? 'completed'
      : 'active';
}

/// Operator text for the promo error codes; anything else falls back to the shared failure text.
String promoFailureText(Loc l, Object error) {
  if (error is ControlApiException) {
    final key = 'prErr.${error.code}';
    final text = l[key];
    if (text != key) return text;
  }
  return failureText(l, error);
}
