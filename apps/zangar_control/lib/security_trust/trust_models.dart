/// Wire shapes of the Control security API (services/home-services/SECURITY_TRUST_API.md).
library;

import 'trust_wire.dart';

export 'trust_case_models.dart';
export 'trust_wire.dart';

/// Operator permissions of the Security & Trust section; the server enforces both on every call.
abstract final class TrustPerm {
  static const read = 'SECURITY_READ';
  static const manage = 'SECURITY_MANAGE';
}

const trustSeverities = ['INFO', 'LOW', 'MEDIUM', 'HIGH'];
const trustResults = ['SUCCESS', 'DENIED'];
const trustEventTypes = [
  'access_denied',
  'write_rate_limited',
  'session_revoked',
  'account_deletion_requested',
  'operator_invited',
  'operator_role_changed',
  'operator_deactivated',
  'operator_activated',
  'specialist_verified',
  'specialist_unverified',
  'client_blocked',
  'client_unblocked',
  'appeal_filed',
  'appeal_decided',
  'specialist_restricted',
  'specialist_unrestricted',
  'company_member_removed',
  'incident_created',
  'incident_changed',
  'fraud_case_opened',
  'fraud_case_decided',
  'risk_rule_changed',
  'security_policy_changed',
];
const incidentStatuses = ['OPEN', 'TRIAGED', 'CONTAINED', 'RESOLVED', 'CLOSED'];
const incidentSeverities = ['P0', 'P1', 'P2', 'P3'];
const incidentCategories = ['ACCESS', 'ACCOUNT', 'FRAUD', 'DATA', 'AVAILABILITY', 'OTHER'];
const caseStatuses = ['OPEN', 'CONFIRMED', 'FALSE_POSITIVE'];
const ruleModes = ['DISABLED', 'MONITOR_ONLY', 'MANUAL_REVIEW', 'ENFORCE'];

/// One step forward at a time; only a resolved incident can be reopened; a closed one never changes.
List<String> nextIncidentStatuses(String status) => switch (status) {
  'OPEN' => const ['TRIAGED'],
  'TRIAGED' => const ['CONTAINED'],
  'CONTAINED' => const ['RESOLVED'],
  'RESOLVED' => const ['CLOSED', 'OPEN'],
  _ => const [],
};

typedef KeyCount = ({String key, int count});
typedef CityCount = ({String? cityId, String? city, int count});
typedef DayCount = ({String date, int count});

class TrustSummary {
  TrustSummary.fromJson(Json j)
    : from = j['from'] as String,
      to = j['to'] as String,
      totalEvents = j['totalEvents'] as int,
      byType = _counts(j['byType']),
      bySeverity = _counts(j['bySeverity']),
      openIncidents = _counts(j['openIncidentsBySeverity']),
      openFraudCases = j['openFraudCases'] as int,
      byCity = [
        for (final r in jsonList(j['byCity']))
          (cityId: r['cityId'] as String?, city: r['city'] as String?, count: r['count'] as int),
      ],
      series = [for (final r in jsonList(j['series'])) (date: r['date'] as String, count: r['count'] as int)];

  final String from;
  final String to;
  final int totalEvents;
  final List<KeyCount> byType;
  final List<KeyCount> bySeverity;
  final List<CityCount> byCity;
  final List<DayCount> series;
  final List<KeyCount> openIncidents;
  final int openFraudCases;

  static List<KeyCount> _counts(Object? v) => [for (final r in jsonList(v)) (key: r['key'] as String, count: r['count'] as int)];
}

class SecurityEvent {
  SecurityEvent.fromJson(Json j)
    : id = j['id'] as int,
      type = j['type'] as String,
      occurredAt = jsonTime(j['occurredAt']),
      actorSubject = j['actorSubject'] as String?,
      actorRole = j['actorRole'] as String,
      action = j['action'] as String,
      resourceType = j['resourceType'] as String?,
      resourceId = j['resourceId'] as String?,
      city = j['city'] as String?,
      correlationId = j['correlationId'] as String?,
      result = j['result'] as String,
      reasonCode = j['reasonCode'] as String?,
      severity = j['severity'] as String;

  final int id;
  final String type;
  final DateTime occurredAt;
  final String? actorSubject;
  final String actorRole;
  final String action;
  final String? resourceType;
  final String? resourceId;
  final String? city;
  final String? correlationId;
  final String result;
  final String? reasonCode;
  final String severity;
}

/// Server filters and sort of the event list; empty values are not sent.
class EventFilter {
  const EventFilter({
    this.type,
    this.severity,
    this.result,
    this.actor = '',
    this.resourceType = '',
    this.resourceId = '',
    this.cityId,
    this.from,
    this.to,
    this.sort = 'occurredAt',
    this.order = 'desc',
  });

  final String? type;
  final String? severity;
  final String? result;
  final String actor;
  final String resourceType;
  final String resourceId;
  final String? cityId;

  /// Inclusive.
  final DateTime? from;

  /// Exclusive.
  final DateTime? to;
  final String sort;
  final String order;

  Map<String, String> query() => {
    'type': ?type,
    'severity': ?severity,
    'result': ?result,
    if (actor.isNotEmpty) 'actor': actor,
    if (resourceType.isNotEmpty) 'resourceType': resourceType,
    if (resourceId.isNotEmpty) 'resourceId': resourceId,
    'cityId': ?cityId,
    if (from != null) 'from': from!.toUtc().toIso8601String(),
    if (to != null) 'to': to!.toUtc().toIso8601String(),
    'sort': sort,
    'order': order,
  };
}
