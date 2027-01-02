import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// Promo code card, edit and re-activation (slots 085, 086) over `/api/v1/control/marketing/promos/{id}`. The code, funding, company and campaign cannot be edited; once the code was used the
/// discount definition is frozen (409 `promo_locked`).
class PromoEdit {
  const PromoEdit({
    required this.kind,
    required this.value,
    required this.startsAt,
    required this.endsAt,
    this.audienceRule,
    this.serviceCode,
    this.minOrderTenge,
    this.maxDiscountTenge,
    this.totalLimit,
    this.perUserLimit,
    this.budgetTenge,
    this.stackable,
  });

  /// fixed | percent
  final String kind;
  final int value;
  final DateTime startsAt;
  final DateTime endsAt;

  /// any | first_order | repeat_order
  final String? audienceRule;
  final String? serviceCode;
  final int? minOrderTenge;
  final int? maxDiscountTenge;
  final int? totalLimit;
  final int? perUserLimit;
  final int? budgetTenge;
  final bool? stackable;

  /// The whole editable set is sent every time: a missing limit means unlimited, not unchanged.
  Map<String, Object?> toJson() => {
    'kind': kind,
    'value': value,
    'startsAt': startsAt.toUtc().toIso8601String(),
    'endsAt': endsAt.toUtc().toIso8601String(),
    'audienceRule': ?audienceRule,
    'serviceCode': serviceCode,
    'minOrderTenge': minOrderTenge,
    'maxDiscountTenge': maxDiscountTenge,
    'totalLimit': totalLimit,
    'perUserLimit': perUserLimit,
    'budgetTenge': budgetTenge,
    'stackable': stackable,
  };
}

/// Who can fund a code. While ZANGAR funding is switched off every new code belongs to a partner company.
abstract class PromoPartnerSource {
  Future<List<({String id, String name})>> fundingPartners();

  /// A code funded by [partnerId] that applies to that company's services only.
  Future<Map<String, dynamic>> createFor(String partnerId, String code, PromoEdit edit);
}

abstract class PromoEditApi {
  /// The promo as the server returns it (same shape as the promo list row).
  Future<Map<String, dynamic>> get(String id);

  Future<Map<String, dynamic>> update(String id, PromoEdit edit);

  Future<Map<String, dynamic>> activate(String id);

  Future<Map<String, dynamic>> deactivate(String id);

  /// `POST /promos`: the editable set plus the code, which is immutable afterwards.
  Future<Map<String, dynamic>> create(String code, PromoEdit edit);
}

class HttpPromoEditApi implements PromoEditApi, PromoPartnerSource {
  HttpPromoEditApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.standard,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Object?> _call(String method, String path, [Object? body]) =>
      controlJson(send, timeout, () {
        final r = http.Request(method, Uri.parse('$baseUrl$path'))
          ..headers['Accept'] = 'application/json';
        if (body != null) {
          r.headers['Content-Type'] = 'application/json';
          r.body = jsonEncode(body);
        }
        return r;
      });

  String _promo(String id) =>
      '/api/v1/control/marketing/promos/${Uri.encodeComponent(id)}';

  @override
  Future<Map<String, dynamic>> get(String id) async =>
      (await _call('GET', _promo(id)))! as Map<String, dynamic>;

  @override
  Future<Map<String, dynamic>> update(String id, PromoEdit edit) async =>
      (await _call('PUT', _promo(id), edit.toJson()))! as Map<String, dynamic>;

  @override
  Future<Map<String, dynamic>> activate(String id) async =>
      (await _call('POST', '${_promo(id)}/activate'))! as Map<String, dynamic>;

  @override
  Future<Map<String, dynamic>> deactivate(String id) async =>
      (await _call('POST', '${_promo(id)}/deactivate'))!
          as Map<String, dynamic>;

  @override
  Future<Map<String, dynamic>> create(String code, PromoEdit edit) async =>
      (await _call('POST', '/api/v1/control/marketing/promos', {
            'code': code,
            ...edit.toJson(),
          }))!
          as Map<String, dynamic>;

  @override
  Future<List<({String id, String name})>> fundingPartners() async => [
    for (final j in (await _call('GET', '/api/v1/control/partners'))! as List<dynamic>)
      (id: (j as Map<String, dynamic>)['id'] as String, name: j['name'] as String),
  ];

  @override
  Future<Map<String, dynamic>> createFor(String partnerId, String code, PromoEdit edit) async =>
      (await _call('POST', '/api/v1/control/marketing/promos', {
            'code': code,
            ...edit.toJson(),
            'funding': 'BUSINESS',
            'partnerId': partnerId,
          }))!
          as Map<String, dynamic>;
}
