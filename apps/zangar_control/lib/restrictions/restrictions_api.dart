import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// What an operator decides when restricting: the internal [reason], the optional text the restricted person can read
/// and the optional end.
typedef RestrictionTerms = ({String reason, String? partyNote, DateTime? expiresAt});

/// The body fields both restriction endpoints share.
Map<String, Object?> restrictionFields(RestrictionTerms terms) => {
  'reason': terms.reason.trim(),
  'partyNote': ?terms.partyNote,
  'expiresAt': ?terms.expiresAt?.toUtc().toIso8601String(),
};

class RestrictionAppeal {
  const RestrictionAppeal({required this.status, required this.createdAt, this.message, this.decisionReason});

  final String? message;

  /// pending, accepted or rejected.
  final String status;
  final DateTime createdAt;
  final String? decisionReason;
}

class Restriction {
  const Restriction({
    required this.id,
    required this.subjectType,
    required this.subjectId,
    required this.source,
    required this.createdAt,
    this.subjectName,
    this.reason,
    this.partyNote,
    this.expiresAt,
    this.liftedAt,
    this.liftKind,
    this.liftReason,
    this.erased = false,
    this.appeal,
  });

  factory Restriction.fromJson(Map<String, dynamic> j) {
    DateTime? at(Object? v) => v == null ? null : DateTime.parse(v as String);
    final a = j['appeal'] as Map<String, dynamic>?;
    return Restriction(
      id: j['id'] as String,
      subjectType: j['subjectType'] as String,
      subjectId: j['subjectId'] as String,
      subjectName: j['subjectName'] as String?,
      reason: j['reason'] as String?,
      partyNote: j['partyNote'] as String?,
      source: j['source'] as String,
      createdAt: DateTime.parse(j['createdAt'] as String),
      expiresAt: at(j['expiresAt']),
      liftedAt: at(j['liftedAt']),
      liftKind: j['liftKind'] as String?,
      liftReason: j['liftReason'] as String?,
      erased: j['erasedAt'] != null,
      appeal: a == null
          ? null
          : RestrictionAppeal(
              message: a['message'] as String?,
              status: a['status'] as String,
              createdAt: DateTime.parse(a['createdAt'] as String),
              decisionReason: a['decisionReason'] as String?,
            ),
    );
  }

  final String id;

  /// client or specialist.
  final String subjectType;
  final String subjectId;
  final String? subjectName;

  /// Internal; null for restrictions older than the record and after erasure.
  final String? reason;
  final String? partyNote;
  final String source;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final DateTime? liftedAt;
  final String? liftKind;
  final String? liftReason;

  /// The texts were removed when the person deleted their account.
  final bool erased;
  final RestrictionAppeal? appeal;

  bool get active => liftedAt == null;
  bool get appealPending => active && appeal?.status == 'pending';
}

/// Restrictions of Control. The server returns and accepts only the kinds the operator may restrict.
abstract interface class RestrictionsApi {
  Future<({int total, List<Restriction> items})> list({
    String? subjectType,
    String? subjectId,
    String state = 'active',
    bool pendingAppeal = false,
    int limit = 20,
    int offset = 0,
  });

  Future<void> decide(String id, {required bool accept, required String reason});

  /// Lifts through the endpoint that restricts this kind.
  Future<void> lift(Restriction restriction, {required String reason});
}

class HttpRestrictionsApi implements RestrictionsApi {
  HttpRestrictionsApi({required this.baseUrl, required this.send, this.timeout = ControlTimeouts.standard});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Object?> _call(String method, String path, {Map<String, String>? query, Map<String, Object?>? body}) {
    final uri = Uri.parse('$baseUrl/api/v1/control$path').replace(queryParameters: query);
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

  @override
  Future<({int total, List<Restriction> items})> list({
    String? subjectType,
    String? subjectId,
    String state = 'active',
    bool pendingAppeal = false,
    int limit = 20,
    int offset = 0,
  }) async {
    final j = (await _call('GET', '/restrictions', query: {
      'subjectType': ?subjectType,
      'subjectId': ?subjectId,
      'state': state,
      'pendingAppeal': '$pendingAppeal',
      'limit': '$limit',
      'offset': '$offset',
    }))! as Map<String, dynamic>;
    return (
      total: j['total'] as int,
      items: [for (final r in (j['items'] as List).cast<Map<String, dynamic>>()) Restriction.fromJson(r)],
    );
  }

  @override
  Future<void> decide(String id, {required bool accept, required String reason}) async {
    await _call('POST', '/restrictions/${Uri.encodeComponent(id)}/appeal-decision',
        body: {'decision': accept ? 'accept' : 'reject', 'reason': reason});
  }

  @override
  Future<void> lift(Restriction restriction, {required String reason}) async {
    final id = Uri.encodeComponent(restriction.subjectId);
    if (restriction.subjectType == 'client') {
      await _call('POST', '/clients/$id/unblock', body: {'reason': reason});
    } else {
      await _call('PUT', '/specialists/$id/restriction', body: {'restricted': false, 'reason': reason});
    }
  }
}
