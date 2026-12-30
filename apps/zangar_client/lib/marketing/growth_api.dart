import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../booking/booking_transport.dart';
import '../booking/http_backend.dart' show HttpBackend;
import '../checkout/scope.dart';

/// The server's preview of a promo code for a service. Amounts are computed by the server only.
class PromoQuote {
  const PromoQuote({required this.code, required this.discountTenge, required this.indicative});
  final String code;
  final int discountTenge;

  /// Computed on a "from" price that is not final yet.
  final bool indicative;

  factory PromoQuote.fromJson(Map<String, dynamic> j) =>
      PromoQuote(code: j['code'] as String, discountTenge: (j['discountTenge'] as num).toInt(), indicative: j['indicative'] as bool? ?? false);
}

/// The customer's referral code, counters and the program terms, exactly as the server reports them.
class MyReferral {
  const MyReferral({
    required this.code,
    required this.attached,
    required this.rewarded,
    required this.attachedToReferrer,
    required this.referrerRewardTenge,
    required this.refereeRewardTenge,
    required this.minOrderTenge,
    required this.maxRewarded,
    required this.rewardValidDays,
  });

  final String code;
  final int attached;
  final int rewarded;
  final bool attachedToReferrer;
  final int referrerRewardTenge;
  final int refereeRewardTenge;
  final int minOrderTenge;
  final int maxRewarded;
  final int rewardValidDays;

  factory MyReferral.fromJson(Map<String, dynamic> j) {
    final t = j['terms'] as Map<String, dynamic>;
    int n(Map<String, dynamic> m, String k) => (m[k] as num).toInt();
    return MyReferral(
      code: j['code'] as String,
      attached: n(j, 'attached'),
      rewarded: n(j, 'rewarded'),
      attachedToReferrer: j['attachedToReferrer'] as bool,
      referrerRewardTenge: n(t, 'referrerRewardTenge'),
      refereeRewardTenge: n(t, 'refereeRewardTenge'),
      minOrderTenge: n(t, 'minOrderTenge'),
      maxRewarded: n(t, 'maxRewardedPerReferrer'),
      rewardValidDays: n(t, 'rewardValidDays'),
    );
  }
}

/// The signed-in customer's marketing endpoints (Home Services `/api/v1/me/marketing/*`). Refusals arrive as
/// [BookingApiException] with the server's stable code.
abstract interface class GrowthApi {
  Future<PromoQuote> quotePromo(String code, String serviceId);
  Future<MyReferral> myReferral();
  Future<void> attachReferral(String code);

  /// How the customer arrived: lowercase tokens only.
  Future<void> attributionTouch(String source, String medium);

  /// A catalogued client event. Only identifiers go in [props]: never a phone, address, code, token or typed text.
  Future<void> reportEvent(String name, {required String dedupeKey, Map<String, String> props = const {}});
}

class HttpGrowthApi implements GrowthApi {
  const HttpGrowthApi(this.transport);

  factory HttpGrowthApi.of(HttpBackend backend) => HttpGrowthApi(BookingTransport(backend.baseUrl, backend.send, backend.timeout));

  final BookingTransport transport;

  static const _base = '/api/v1/me/marketing';

  Future<Object?> _post(String path, Object body, {Set<int> ok = const {200}}) => transport.json(
        () => http.Request('POST', transport.uri('$_base$path'))
          ..headers.addAll(BookingTransport.jsonHeaders)
          ..body = jsonEncode(body),
        ok: ok,
      );

  @override
  Future<PromoQuote> quotePromo(String code, String serviceId) async =>
      PromoQuote.fromJson(await _post('/promo/quote', {'code': code, 'serviceId': serviceId}) as Map<String, dynamic>);

  @override
  Future<MyReferral> myReferral() async =>
      MyReferral.fromJson(await transport.json(() => transport.get(transport.uri('$_base/referral'))) as Map<String, dynamic>);

  @override
  Future<void> attachReferral(String code) async => _post('/referral/attach', {'code': code}, ok: const {204});

  @override
  Future<void> attributionTouch(String source, String medium) async => _post('/attribution', {'source': source, 'medium': medium}, ok: const {204});

  @override
  Future<void> reportEvent(String name, {required String dedupeKey, Map<String, String> props = const {}}) async =>
      _post('/events', {'name': name, 'dedupeKey': dedupeKey, 'service': 'home-services', 'props': props}, ok: const {202});
}

/// Null when the running backend has no marketing contract: the entry points are then not shown.
GrowthApi? growthApiFrom(Object api) => api is HttpBackend ? HttpGrowthApi.of(api) : api is GrowthApi ? api : null;

GrowthApi? growthApiOf(BuildContext context) => growthApiFrom(CheckoutScope.of(context).api);

/// Fire and forget: analytics never blocks, fails or delays what the customer is doing.
void reportMarketingEvent(GrowthApi? api, String name, {required String dedupeKey, Map<String, String> props = const {}}) {
  if (api == null) return;
  unawaited(api.reportEvent(name, dedupeKey: dedupeKey, props: props).catchError((Object _) {}));
}
