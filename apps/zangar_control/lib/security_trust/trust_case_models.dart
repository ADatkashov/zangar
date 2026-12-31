/// Incidents, fraud cases and risk rules.
library;

import 'trust_wire.dart';

class Incident {
  Incident.fromJson(Json j)
    : id = j['id'] as String,
      title = j['title'] as String,
      category = j['category'] as String,
      severity = j['severity'] as String,
      status = j['status'] as String,
      assignee = j['assignee'] as String?,
      version = j['version'] as int,
      createdBy = j['createdBy'] as String,
      createdAt = jsonTime(j['createdAt']),
      updatedAt = jsonTime(j['updatedAt']);

  final String id;
  final String title;
  final String category;
  final String severity;
  final String status;
  final String? assignee;
  final int version;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get closed => status == 'CLOSED';
}

class TimelineEntry {
  TimelineEntry.fromJson(Json j)
    : id = j['id'] as int,
      kind = j['kind'] as String,
      from = j['from'] as String?,
      to = j['to'] as String?,
      reason = j['reason'] as String,
      actor = j['actor'] as String,
      createdAt = jsonTime(j['createdAt']);

  final int id;
  final String kind;
  final String? from;
  final String? to;
  final String reason;
  final String actor;
  final DateTime createdAt;
}

class IncidentDetail {
  IncidentDetail.fromJson(Json j)
    : incident = Incident.fromJson(j['incident'] as Json),
      timeline = [for (final r in jsonList(j['timeline'])) TimelineEntry.fromJson(r)];

  final Incident incident;
  final List<TimelineEntry> timeline;
}

class FraudCase {
  FraudCase.fromJson(Json j)
    : id = j['id'] as String,
      ruleKey = j['ruleKey'] as String,
      subjectId = j['subjectId'] as String,
      status = j['status'] as String,
      createdAt = jsonTime(j['createdAt']),
      updatedAt = jsonTime(j['updatedAt']);

  final String id;
  final String ruleKey;
  final String subjectId;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get open => status == 'OPEN';
}

class FraudSignal {
  FraudSignal.fromJson(Json j)
    : ruleVersion = j['ruleVersion'] as int,
      ruleKey = j['ruleKey'] as String,
      observed = j['observed'] as int,
      threshold = j['threshold'] as int,
      windowMinutes = j['windowMinutes'] as int,
      facts = [...?(j['facts'] as List?)?.cast<String>()],
      createdAt = jsonTime(j['createdAt']);

  /// What was counted, "time reference", newest first; empty for signals stored before V124.
  final List<String> facts;
  final String ruleKey;
  final int ruleVersion;
  final int observed;
  final int threshold;
  final int windowMinutes;
  final DateTime createdAt;
}

class CaseEvent {
  CaseEvent.fromJson(Json j)
    : status = j['status'] as String,
      reason = j['reason'] as String,
      actor = j['actor'] as String,
      createdAt = jsonTime(j['createdAt']);

  final String status;
  final String reason;
  final String actor;
  final DateTime createdAt;
}

class FraudDetail {
  FraudDetail.fromJson(Json j)
    : fraudCase = FraudCase.fromJson(j['fraudCase'] as Json),
      signals = [for (final r in jsonList(j['signals'])) FraudSignal.fromJson(r)],
      history = [for (final r in jsonList(j['history'])) CaseEvent.fromJson(r)];

  final FraudCase fraudCase;
  final List<FraudSignal> signals;
  final List<CaseEvent> history;
}

class RiskRule {
  RiskRule.fromJson(Json j)
    : key = j['key'] as String,
      version = j['version'] as int,
      mode = j['mode'] as String,
      threshold = j['threshold'] as int,
      windowMinutes = j['windowMinutes'] as int,
      reason = j['reason'] as String,
      changedBy = j['changedBy'] as String,
      enforceable = j['enforceable'] as bool? ?? false,
      createdAt = jsonTime(j['createdAt']);

  final String key;
  final int version;
  final String mode;
  final int threshold;
  final int windowMinutes;
  final String reason;
  final String changedBy;

  /// The server accepts ENFORCE for this rule: it refuses one action.
  final bool enforceable;
  final DateTime createdAt;
}
