import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';
import 'trust_access_models.dart';
import 'trust_models.dart';
import 'trust_policy_models.dart';

/// Security & Trust endpoints of Control. Reads need SECURITY_READ, changes SECURITY_MANAGE.
abstract interface class TrustApi {
  Future<TrustSummary> summary(int days);
  Future<TrustPage<SecurityEvent>> events(EventFilter filter, {int limit = 20, int offset = 0});

  Future<TrustPage<Incident>> incidents({String? status, String? severity, String? category, int limit = 20, int offset = 0});
  Future<IncidentDetail> incident(String id);
  Future<IncidentDetail> createIncident({required String title, required String category, required String severity, required String reason});
  Future<IncidentDetail> assignIncident(String id, {required String? assignee, required String reason, required int version});
  Future<IncidentDetail> changeSeverity(String id, {required String severity, required String reason, required int version});
  Future<IncidentDetail> changeStatus(String id, {required String status, required String reason, required int version});

  Future<TrustPage<FraudCase>> fraudCases({String? status, String? rule, int limit = 20, int offset = 0});
  Future<FraudDetail> fraudCase(String id);
  Future<FraudDetail> decide(String id, {required String decision, required String reason});

  Future<List<RoleGrant>> roles();
  Future<DeletionPage> deletionRequests({String? status, int limit = 20, int offset = 0});

  Future<List<RiskRule>> rules();
  Future<List<RiskRule>> ruleHistory(String key);
  Future<RiskRule> changeRule(String key, {required String mode, required int threshold, required int windowMinutes, required String reason, required int version});

  Future<List<PolicySummary>> policies();
  Future<PolicyDetail> policy(String key);
  Future<PolicyDetail> draftPolicy(String key, {required int basedOn, required String reason, String? title, String? body, int? restoredFrom});
  Future<PolicyDetail> decidePolicy(String key, int version, {required String decision, required String reason});
}

class HttpTrustApi implements TrustApi {
  HttpTrustApi({required this.baseUrl, required this.send, this.timeout = ControlTimeouts.standard});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  static const _root = '/api/v1/control/security';

  Future<Object?> _call(String method, String path, {Map<String, String>? query, Map<String, Object?>? body}) {
    final uri = Uri.parse('$baseUrl$_root$path').replace(queryParameters: query == null || query.isEmpty ? null : query);
    return controlJson(send, timeout, () {
      final request = http.Request(method, uri)..headers['Accept'] = 'application/json';
      if (body != null) {
        request
          ..headers['Content-Type'] = 'application/json'
          ..body = jsonEncode(body);
      }
      return request;
    });
  }

  Future<Json> _object(String method, String path, {Map<String, String>? query, Map<String, Object?>? body}) async =>
      (await _call(method, path, query: query, body: body))! as Json;

  Future<List<RiskRule>> _rules(String path) async =>
      [for (final r in ((await _call('GET', path))! as List).cast<Json>()) RiskRule.fromJson(r)];

  static Map<String, String> _paged(int limit, int offset, Map<String, String?> filters) => {
    for (final e in filters.entries) e.key: ?e.value,
    'limit': '$limit',
    'offset': '$offset',
  };

  String _incident(String id) => '/incidents/${Uri.encodeComponent(id)}';

  @override
  Future<TrustSummary> summary(int days) async => TrustSummary.fromJson(await _object('GET', '/summary', query: {'days': '$days'}));

  @override
  Future<TrustPage<SecurityEvent>> events(EventFilter filter, {int limit = 20, int offset = 0}) async => parseTrustPage(
    await _object('GET', '/events', query: {...filter.query(), 'limit': '$limit', 'offset': '$offset'}),
    SecurityEvent.fromJson,
  );

  @override
  Future<TrustPage<Incident>> incidents({String? status, String? severity, String? category, int limit = 20, int offset = 0}) async =>
      parseTrustPage(
        await _object('GET', '/incidents', query: _paged(limit, offset, {'status': status, 'severity': severity, 'category': category})),
        Incident.fromJson,
      );

  @override
  Future<IncidentDetail> incident(String id) async => IncidentDetail.fromJson(await _object('GET', _incident(id)));

  @override
  Future<IncidentDetail> createIncident({required String title, required String category, required String severity, required String reason}) async =>
      IncidentDetail.fromJson(
        await _object('POST', '/incidents', body: {'title': title, 'category': category, 'severity': severity, 'reason': reason}),
      );

  @override
  Future<IncidentDetail> assignIncident(String id, {required String? assignee, required String reason, required int version}) async =>
      IncidentDetail.fromJson(
        await _object('PUT', '${_incident(id)}/assignment', body: {'assignee': assignee, 'reason': reason, 'version': version}),
      );

  @override
  Future<IncidentDetail> changeSeverity(String id, {required String severity, required String reason, required int version}) async =>
      IncidentDetail.fromJson(
        await _object('PUT', '${_incident(id)}/severity', body: {'severity': severity, 'reason': reason, 'version': version}),
      );

  @override
  Future<IncidentDetail> changeStatus(String id, {required String status, required String reason, required int version}) async =>
      IncidentDetail.fromJson(
        await _object('POST', '${_incident(id)}/status', body: {'status': status, 'reason': reason, 'version': version}),
      );

  @override
  Future<TrustPage<FraudCase>> fraudCases({String? status, String? rule, int limit = 20, int offset = 0}) async => parseTrustPage(
    await _object('GET', '/fraud-cases', query: _paged(limit, offset, {'status': status, 'rule': rule})),
    FraudCase.fromJson,
  );

  @override
  Future<FraudDetail> fraudCase(String id) async =>
      FraudDetail.fromJson(await _object('GET', '/fraud-cases/${Uri.encodeComponent(id)}'));

  @override
  Future<FraudDetail> decide(String id, {required String decision, required String reason}) async => FraudDetail.fromJson(
    await _object('POST', '/fraud-cases/${Uri.encodeComponent(id)}/decision', body: {'decision': decision, 'reason': reason}),
  );

  @override
  Future<List<RoleGrant>> roles() async =>
      [for (final r in ((await _call('GET', '/roles'))! as List).cast<Json>()) RoleGrant.fromJson(r)];

  @override
  Future<DeletionPage> deletionRequests({String? status, int limit = 20, int offset = 0}) async => DeletionPage.fromJson(
    await _object('GET', '/deletion-requests', query: _paged(limit, offset, {'status': status})),
  );

  @override
  Future<List<RiskRule>> rules() => _rules('/rules');

  @override
  Future<List<RiskRule>> ruleHistory(String key) => _rules('/rules/${Uri.encodeComponent(key)}/history');

  @override
  Future<RiskRule> changeRule(String key, {required String mode, required int threshold, required int windowMinutes, required String reason, required int version}) async =>
      RiskRule.fromJson(
        await _object(
          'PUT',
          '/rules/${Uri.encodeComponent(key)}',
          body: {'mode': mode, 'threshold': threshold, 'windowMinutes': windowMinutes, 'reason': reason, 'version': version},
        ),
      );

  String _policy(String key) => '/policies/${Uri.encodeComponent(key)}';

  @override
  Future<List<PolicySummary>> policies() async =>
      [for (final p in ((await _call('GET', '/policies'))! as List).cast<Json>()) PolicySummary.fromJson(p)];

  @override
  Future<PolicyDetail> policy(String key) async => PolicyDetail.fromJson(await _object('GET', _policy(key)));

  @override
  Future<PolicyDetail> draftPolicy(String key, {required int basedOn, required String reason, String? title, String? body, int? restoredFrom}) async =>
      PolicyDetail.fromJson(
        await _object(
          'POST',
          '${_policy(key)}/versions',
          body: {'basedOn': basedOn, 'reason': reason, 'title': ?title, 'body': ?body, 'restoredFrom': ?restoredFrom},
        ),
      );

  @override
  Future<PolicyDetail> decidePolicy(String key, int version, {required String decision, required String reason}) async =>
      PolicyDetail.fromJson(
        await _object('POST', '${_policy(key)}/versions/$version/decision', body: {'decision': decision, 'reason': reason}),
      );
}
