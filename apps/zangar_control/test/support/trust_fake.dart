import 'package:material_ui/material_ui.dart';
import 'package:zangar_control/admin/access.dart';
import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/security_trust/trust_access_models.dart';
import 'package:zangar_control/security_trust/trust_api.dart';
import 'package:zangar_control/security_trust/trust_models.dart';
import 'package:zangar_control/security_trust/trust_policy_models.dart';
import 'package:zangar_control/shell/app_settings.dart';
import 'package:zangar_control/shell/control_backends.dart';
import 'package:zangar_control/shell/control_shell.dart';

import '../catalog_test.dart' show FakeCatalog;
import '../onboarding_test.dart' show FakePartners;
import '../support_test.dart' show FakeSupport;
import '../ui_test.dart' show FakeApi;
import 'admin_fakes.dart';

const trustPerms = {'SECURITY_READ', 'SECURITY_MANAGE', 'ADMINS_MANAGE', 'ORDERS_READ'};

const _at = '2026-12-28T14:05:00+05:00';

Json incidentJson({String status = 'OPEN', String severity = 'P1', String? assignee, int version = 1, String id = 'inc-1'}) => {
  'id': id,
  'title': 'Подозрительные входы в кабинет компании',
  'category': 'ACCESS',
  'severity': severity,
  'status': status,
  'assignee': assignee,
  'cityId': null,
  'version': version,
  'createdBy': 'me-1',
  'createdAt': _at,
  'updatedAt': _at,
};

/// In-memory server for the section; errors are thrown as the real client would throw them.
class FakeTrust implements TrustApi {
  final calls = <String>[];
  Object? readError;
  Object? writeError;
  bool empty = false;
  Json incidentState = incidentJson();
  String caseStatus = 'OPEN';
  int ruleVersion = 2;
  EventFilter? lastFilter;
  final eventOffsets = <int>[];
  bool executionEnabled = false;

  @override
  Future<List<RoleGrant>> roles() async => _read('roles', const [
    RoleGrant('super_admin', ['SECURITY_READ', 'SECURITY_MANAGE']),
    RoleGrant('support', ['CLIENTS_READ']),
  ]);

  @override
  Future<DeletionPage> deletionRequests({String? status, int limit = 20, int offset = 0}) async {
    final items = [
      if (!empty && (status == null || status == 'pending'))
        DeletionRequest(
          subject: '0f6b2a9e-5d1c-4a7e-9a51-2c6f0e1b7d34',
          status: 'pending',
          requestedAt: DateTime.parse(_at),
          scheduledFor: DateTime.parse(_at).add(const Duration(days: 30)),
        ),
    ];
    return _read('deletions $status', DeletionPage(executionEnabled: executionEnabled, total: items.length, items: items));
  }
  int eventTotal = 45;
  String policyAuthor = 'other-operator';
  String policyStatus = 'PENDING';

  PolicyDetail _policyDetail(String key) => PolicyDetail(key, [
    if (!empty)
      PolicyVersion(
        version: 2,
        title: 'Резервные копии',
        body: 'Ежедневно.',
        reason: 'уточнение',
        author: policyAuthor,
        createdAt: DateTime.parse(_at),
        status: policyStatus,
        inForce: policyStatus == 'APPROVED',
      ),
    if (!empty)
      PolicyVersion(
        version: 1,
        title: 'Резервные копии',
        body: 'Еженедельно.',
        reason: 'первая версия',
        author: 'other-operator',
        createdAt: DateTime.parse(_at),
        status: 'APPROVED',
        inForce: policyStatus != 'APPROVED',
        decidedBy: 'approver',
        decidedAt: DateTime.parse(_at),
        decisionReason: 'ok',
      ),
  ]);

  @override
  Future<List<PolicySummary>> policies() async => _read('policies', [
    PolicySummary(
      key: 'backup',
      latestVersion: empty ? 0 : 2,
      inForceVersion: empty ? null : 1,
      inForceTitle: empty ? null : 'Резервные копии',
      pendingVersion: empty || policyStatus != 'PENDING' ? null : 2,
    ),
  ]);

  @override
  Future<PolicyDetail> policy(String key) async => _read('policy:$key', _policyDetail(key));

  @override
  Future<PolicyDetail> draftPolicy(String key, {required int basedOn, required String reason, String? title, String? body, int? restoredFrom}) async {
    _write('draft:$key:$basedOn:${restoredFrom ?? '$title|$body'}:$reason');
    return _policyDetail(key);
  }

  @override
  Future<PolicyDetail> decidePolicy(String key, int version, {required String decision, required String reason}) async {
    _write('decide-policy:$key:$version:$decision:$reason');
    policyStatus = decision;
    return _policyDetail(key);
  }

  T _read<T>(String call, T value) {
    calls.add(call);
    if (readError != null) throw readError!;
    return value;
  }

  void _write(String call) {
    calls.add(call);
    if (writeError != null) throw writeError!;
  }

  @override
  Future<TrustSummary> summary(int days) async => _read(
    'summary:$days',
    TrustSummary.fromJson({
      'from': '2026-11-30',
      'to': '2026-12-29',
      'totalEvents': empty ? 0 : 12,
      'byType': empty ? [] : [{'key': 'access_denied', 'count': 7}, {'key': 'session_revoked', 'count': 3}, {'key': 'risk_rule_changed', 'count': 2}],
      'bySeverity': empty ? [] : [{'key': 'MEDIUM', 'count': 9}, {'key': 'HIGH', 'count': 3}],
      'byCity': empty ? [] : [{'cityId': 'c-1', 'city': 'almaty', 'count': 3}, {'cityId': null, 'city': null, 'count': 9}],
      'series': [
        for (var i = 0; i < days; i++) {'date': '2026-12-${(i % 28) + 1}', 'count': empty ? 0 : (i * 7) % 5},
      ],
      'openIncidentsBySeverity': empty ? [] : [{'key': 'P1', 'count': 1}],
      'openFraudCases': empty ? 0 : 2,
    }),
  );

  Json _event(int id) => {
    'id': id,
    'type': id.isEven ? 'company_member_removed' : 'access_denied',
    'occurredAt': _at,
    'actorSubject': 'subject-$id',
    'actorRole': 'business',
    'action': id.isEven ? 'company.member_remove' : 'access.denied',
    'resourceType': id.isEven ? 'partner_member' : null,
    'resourceId': id.isEven ? 'member-$id' : null,
    'cityId': 'c-1',
    'city': 'almaty',
    'correlationId': 'corr-$id',
    'result': id.isEven ? 'SUCCESS' : 'DENIED',
    'reasonCode': null,
    'severity': id.isEven ? 'MEDIUM' : 'HIGH',
  };

  @override
  Future<TrustPage<SecurityEvent>> events(EventFilter filter, {int limit = 20, int offset = 0}) async {
    lastFilter = filter;
    eventOffsets.add(offset);
    final total = empty ? 0 : eventTotal;
    return _read('events', (
      total: total,
      items: [for (var i = offset + 1; i <= total && i <= offset + limit; i++) SecurityEvent.fromJson(_event(i))],
    ));
  }

  @override
  Future<TrustPage<Incident>> incidents({String? status, String? severity, String? category, int limit = 20, int offset = 0}) async =>
      _read('incidents:$status:$severity:$category', (
        total: empty ? 0 : 1,
        items: [if (!empty) Incident.fromJson(incidentState)],
      ));

  IncidentDetail _detail() => IncidentDetail.fromJson({
    'incident': incidentState,
    'timeline': [
      {'id': 1, 'kind': 'CREATED', 'from': null, 'to': 'OPEN', 'reason': 'Много отказов в доступе', 'actor': 'me-1', 'createdAt': _at},
    ],
  });

  @override
  Future<IncidentDetail> incident(String id) async => _read('incident:$id', _detail());

  @override
  Future<IncidentDetail> createIncident({required String title, required String category, required String severity, required String reason}) async {
    _write('create:$title:$category:$severity:$reason');
    return _detail();
  }

  @override
  Future<IncidentDetail> assignIncident(String id, {required String? assignee, required String reason, required int version}) async {
    _write('assign:$assignee:$reason:$version');
    incidentState = {...incidentState, 'assignee': assignee, 'version': version + 1};
    return _detail();
  }

  @override
  Future<IncidentDetail> changeSeverity(String id, {required String severity, required String reason, required int version}) async {
    _write('severity:$severity:$reason:$version');
    incidentState = {...incidentState, 'severity': severity, 'version': version + 1};
    return _detail();
  }

  @override
  Future<IncidentDetail> changeStatus(String id, {required String status, required String reason, required int version}) async {
    _write('status:$status:$reason:$version');
    incidentState = {...incidentState, 'status': status, 'version': version + 1};
    return _detail();
  }

  Json _case() => {
    'id': 'case-1',
    'ruleKey': 'repeated_access_denied',
    'subjectId': 'subject-7f3a',
    'status': caseStatus,
    'createdAt': _at,
    'updatedAt': _at,
  };

  @override
  Future<TrustPage<FraudCase>> fraudCases({String? status, String? rule, int limit = 20, int offset = 0}) async =>
      _read('cases:$status:$rule', (total: empty ? 0 : 1, items: [if (!empty) FraudCase.fromJson(_case())]));

  FraudDetail _caseDetail() => FraudDetail.fromJson({
    'fraudCase': _case(),
    'signals': [
      {'id': 3, 'ruleKey': 'repeated_access_denied', 'ruleVersion': 2, 'observed': 5, 'threshold': 3, 'windowMinutes': 60, 'explanation': 'x', 'facts': ['$_at GET /api/v1/partner/me'], 'createdAt': _at},
    ],
    'history': [
      {'id': 1, 'status': 'OPEN', 'reason': 'Rule matched', 'actor': 'system', 'createdAt': _at},
    ],
  });

  @override
  Future<FraudDetail> fraudCase(String id) async => _read('case:$id', _caseDetail());

  @override
  Future<FraudDetail> decide(String id, {required String decision, required String reason}) async {
    _write('decide:$decision:$reason');
    caseStatus = decision;
    return _caseDetail();
  }

  RiskRule _rule(String key, int version) => RiskRule.fromJson({
    'key': key,
    'version': version,
    'mode': 'MONITOR_ONLY',
    'threshold': 8,
    'windowMinutes': 60,
    'reason': 'Начальные значения',
    'changedBy': 'system',
    'createdAt': _at,
    'enforceable': key == 'client_booking_burst',
  });

  @override
  Future<List<RiskRule>> rules() async => _read('rules', [
    if (!empty)
      for (final k in ['client_booking_burst', 'client_cancellation_burst', 'repeated_access_denied']) _rule(k, ruleVersion),
  ]);

  @override
  Future<List<RiskRule>> ruleHistory(String key) async => _read('history:$key', [_rule(key, 2), _rule(key, 1)]);

  @override
  Future<RiskRule> changeRule(String key, {required String mode, required int threshold, required int windowMinutes, required String reason, required int version}) async {
    _write('rule:$key:$mode:$threshold:$windowMinutes:$reason:$version');
    ruleVersion = version + 1;
    return _rule(key, ruleVersion);
  }
}

const trustForbiddenError = ControlApiException(403, 'forbidden');

Widget trustShell(ControlAccess access, FakeTrust trust, {AppSettings? settings}) => ControlBackends(
  trust: trust,
  child: ListenableBuilder(
    listenable: access,
    builder: (context, _) => ControlShell(
      api: FakeApi([]),
      partners: FakePartners(),
      support: FakeSupport(),
      catalog: FakeCatalog(),
      access: access,
      settings: settings ?? AppSettings(),
      onSignOut: () {},
    ),
  ),
);

ControlAccess trustAccess([Set<String> perms = trustPerms]) => makeAccess(admin: FakeAdmin(perms: perms));
