import '../booking/models.dart' show ContractUnavailable;

/// The customer's marketing consent and delivery preferences (Home Services `/api/v1/me/marketing/consent`).
/// Consent is opt-in: a customer who never opened this screen has every channel off.
class MarketingConsent {
  const MarketingConsent({required this.push, required this.sms, required this.email, required this.quietStartMinute, required this.quietEndMinute, required this.maxPerWeek});

  final bool push;
  final bool sms;
  final bool email;

  /// Quiet hours in minutes from local midnight (0..1439), Asia/Almaty on the server. Equal values mean "no quiet hours".
  final int quietStartMinute;
  final int quietEndMinute;

  /// Marketing pushes per week the customer accepts (0..7).
  final int maxPerWeek;

  bool get hasQuietHours => quietStartMinute != quietEndMinute;

  MarketingConsent copyWith({bool? push, int? quietStartMinute, int? quietEndMinute, int? maxPerWeek}) => MarketingConsent(
        push: push ?? this.push,
        sms: sms,
        email: email,
        quietStartMinute: quietStartMinute ?? this.quietStartMinute,
        quietEndMinute: quietEndMinute ?? this.quietEndMinute,
        maxPerWeek: maxPerWeek ?? this.maxPerWeek,
      );

  factory MarketingConsent.fromJson(Map<String, dynamic> j) => MarketingConsent(
        push: j['push'] as bool,
        sms: j['sms'] as bool,
        email: j['email'] as bool,
        quietStartMinute: (j['quietStartMinute'] as num).toInt(),
        quietEndMinute: (j['quietEndMinute'] as num).toInt(),
        maxPerWeek: (j['maxPerWeek'] as num).toInt(),
      );
}

abstract interface class ConsentApi {
  Future<MarketingConsent> consent();

  /// Sends only the fields that change; the server leaves the others as they are and returns the stored state.
  Future<MarketingConsent> updateConsent({bool? push, int? quietStartMinute, int? quietEndMinute, int? maxPerWeek});
}

/// Wired into the real app until a ConsentApi exists: every call reports the missing contract honestly.
class NotConnectedConsentApi implements ConsentApi {
  const NotConnectedConsentApi();
  static const _e = ContractUnavailable('no marketing consent API in this environment');

  @override
  Future<MarketingConsent> consent() async => throw _e;

  @override
  Future<MarketingConsent> updateConsent({bool? push, int? quietStartMinute, int? quietEndMinute, int? maxPerWeek}) async => throw _e;
}
