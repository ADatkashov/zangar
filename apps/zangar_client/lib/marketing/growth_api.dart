import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart' show SignInPhase;
import '../booking/booking_transport.dart';
import '../booking/http_backend.dart' show HttpBackend;
import '../checkout/scope.dart';
import '../shell/scope.dart';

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

/// The directions an event can belong to, as the backend's analytics name them.
const homeServicesDirection = 'home-services';
const beautyDirection = 'beauty';

/// The signed-in customer's marketing endpoints (Home Services `/api/v1/me/marketing/*`). Refusals arrive as
/// [BookingApiException] with the server's stable code.
abstract interface class GrowthApi {
  Future<MyReferral> myReferral();
  Future<void> attachReferral(String code);

  /// How the customer arrived: lowercase tokens only.
  Future<void> attributionTouch(String source, String medium);

  /// A catalogued client event. Only identifiers go in [props]: never a phone, address, code, token or typed text.
  Future<void> reportEvent(String name, {required String dedupeKey, Map<String, Object> props = const {}, String service = homeServicesDirection});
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
  Future<MyReferral> myReferral() async =>
      MyReferral.fromJson(await transport.json(() => transport.get(transport.uri('$_base/referral'))) as Map<String, dynamic>);

  @override
  Future<void> attachReferral(String code) async => _post('/referral/attach', {'code': code}, ok: const {204});

  @override
  Future<void> attributionTouch(String source, String medium) async => _post('/attribution', {'source': source, 'medium': medium}, ok: const {204});

  @override
  Future<void> reportEvent(String name, {required String dedupeKey, Map<String, Object> props = const {}, String service = homeServicesDirection}) async =>
      _post('/events', {'name': name, 'dedupeKey': dedupeKey, 'service': service, 'props': props}, ok: const {202});
}

/// Null when the running backend has no marketing contract: the entry points are then not shown.
GrowthApi? growthApiFrom(Object api) => api is HttpBackend ? HttpGrowthApi.of(api) : api is GrowthApi ? api : null;

GrowthApi? growthApiOf(BuildContext context) => growthApiFrom(CheckoutScope.of(context).api);

/// Fire and forget: analytics never blocks, fails or delays what the customer is doing.
void reportMarketingEvent(GrowthApi? api, String name,
    {required String dedupeKey, Map<String, Object> props = const {}, String service = homeServicesDirection}) {
  if (api == null) return;
  unawaited(api.reportEvent(name, dedupeKey: dedupeKey, props: props, service: service).catchError((Object _) {}));
}

/// [growthApiOf] for a signed-in customer only: guests report nothing. Safe to call from `initState`.
GrowthApi? signedInGrowthOf(BuildContext context) {
  final auth = context.getInheritedWidgetOfExactType<ShellScope>()?.auth;
  if (auth != null && auth.phase != SignInPhase.signedIn) return null;
  final api = context.getInheritedWidgetOfExactType<CheckoutScope>()?.api;
  return api == null ? null : growthApiFrom(api);
}

/// A key for an action that counts every time the customer does it. It carries no identifier of an order or a person.
String marketingEventKey(String prefix) => '$prefix:${DateTime.now().microsecondsSinceEpoch}';

/// Today, for events that count at most once a day.
String marketingDay() => DateTime.now().toIso8601String().substring(0, 10);
