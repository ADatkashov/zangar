import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/models.dart';
import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// Operator roles (ADR-016). Wire codes are the snake_case names.
const operatorRoles = [
  'super_admin',
  'support',
  'finance',
  'catalog',
  'analyst',
  'marketing_admin',
  'marketing_manager',
  'marketing_analyst',
];

typedef OperatorMe = ({
  String subject,
  String? role,
  bool bootstrap,
  Set<String> permissions,
});

typedef Operator = ({
  String subject,
  String displayName,
  String role,
  bool active,
  String invitedBy,
  DateTime createdAt,
  DateTime updatedAt,
  DateTime? deactivatedAt,
});

typedef OperatorPage = ({
  int total,
  List<Operator> items,
  List<String> bootstrapSubjects,
});

typedef AuditEntry = ({
  int id,
  String actorSubject,
  String actorRole,
  String action,
  String targetType,
  String targetId,
  Map<String, dynamic>? before,
  Map<String, dynamic>? after,
  String? reason,
  DateTime createdAt,
});

typedef AuditPage = ({int total, List<AuditEntry> items});

/// One change of a setting, catalogue item or moderation decision.
typedef ConfigurationEntry = ({int id, String actorSubject, String action, String resourceId, DateTime createdAt});

typedef ConfigurationPage = ({int total, List<ConfigurationEntry> items});

ConfigurationPage parseConfigurationPage(Map<String, dynamic> json) => (
  total: (json['total'] as num).toInt(),
  items: [
    for (final e in (json['items'] as List).cast<Map<String, dynamic>>())
      (
        id: (e['id'] as num).toInt(),
        actorSubject: e['actorSubject'] as String,
        action: e['action'] as String,
        resourceId: e['resourceId'] as String,
        createdAt: DateTime.parse(e['createdAt'] as String),
      ),
  ],
);

abstract interface class AdminApi {
  Future<ConfigurationPage> configurationLog({String? actor, String? resourceId, int limit = 50, int offset = 0});

  /// The caller's own role; `role` is null when no operator assignment exists.
  Future<OperatorMe> me();

  Future<OperatorPage> list({
    String? role,
    bool? active,
    String q = '',
    int limit = 20,
    int offset = 0,
  });

  /// The list under the same filters as server CSV (audited).
  Future<String> exportCsv({String? role, bool? active, String q = ''});

  Future<Operator> invite({
    required String subject,
    required String displayName,
    required String role,
  });

  Future<Operator> changeRole(String subject, String role, {String? reason});

  Future<Operator> deactivate(String subject, {String? reason});

  Future<Operator> activate(String subject, {String? reason});

  /// Newest first. Sessions and security events of operators are NOT available
  /// from this service (they live in Keycloak); screens 106/108 show an honest absence.
  Future<AuditPage> auditLog({
    String? actor,
    String? action,
    String? targetType,
    String? targetId,
    DateTime? from,
    DateTime? to,
    int limit = 50,
    int offset = 0,
  });
}

DateTime _instant(String iso) => DateTime.parse(iso);

OperatorMe parseOperatorMe(Map<String, dynamic> j) => (
  subject: j['subject'] as String,
  role: j['role'] as String?,
  bootstrap: j['bootstrap'] as bool,
  permissions: {for (final p in j['permissions'] as List) p as String},
);

Operator parseOperator(Map<String, dynamic> j) => (
  subject: j['subject'] as String,
  displayName: j['displayName'] as String,
  role: j['role'] as String,
  active: j['active'] as bool,
  invitedBy: j['invitedBy'] as String,
  createdAt: _instant(j['createdAt'] as String),
  updatedAt: _instant(j['updatedAt'] as String),
  deactivatedAt: j['deactivatedAt'] == null
      ? null
      : _instant(j['deactivatedAt'] as String),
);

OperatorPage parseOperatorPage(Map<String, dynamic> j) => (
  total: j['total'] as int,
  items: [
    for (final r in (j['items'] as List).cast<Map<String, dynamic>>())
      parseOperator(r),
  ],
  bootstrapSubjects: [
    for (final s in (j['bootstrapSubjects'] as List)) s as String,
  ],
);

AuditPage parseAuditPage(Map<String, dynamic> j) => (
  total: j['total'] as int,
  items: [
    for (final r in (j['items'] as List).cast<Map<String, dynamic>>())
      (
        id: r['id'] as int,
        actorSubject: r['actorSubject'] as String,
        actorRole: r['actorRole'] as String,
        action: r['action'] as String,
        targetType: r['targetType'] as String,
        targetId: r['targetId'] as String,
        before: r['before'] as Map<String, dynamic>?,
        after: r['after'] as Map<String, dynamic>?,
        reason: r['reason'] as String?,
        createdAt: _instant(r['createdAt'] as String),
      ),
  ],
);

/// HTTP implementation over the authorised Control sender (same contract as the other Control clients).
class HttpAdminApi implements AdminApi {
  HttpAdminApi({
    required this.baseUrl,
    required this.send,
    this.timeout = ControlTimeouts.standard,
  });

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  http.Request _req(String method, String path, [Map<String, String>? query]) {
    final uri = Uri.parse(
      '$baseUrl/api/v1/control$path',
    ).replace(queryParameters: query == null || query.isEmpty ? null : query);
    return http.Request(method, uri)..headers['Accept'] = 'application/json';
  }

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, String>? q,
  ]) async =>
      (await controlJson(send, timeout, () => _req('GET', path, q)))!
          as Map<String, dynamic>;

  Future<Map<String, dynamic>> _write(
    String method,
    String path,
    Map<String, Object?> body,
  ) async =>
      (await controlJson(
            send,
            timeout,
            () => _req(method, path)
              ..headers['Content-Type'] = 'application/json'
              ..body = jsonEncode(body),
          ))!
          as Map<String, dynamic>;

  @override
  Future<OperatorMe> me() async => parseOperatorMe(await _get('/me'));

  @override
  Future<OperatorPage> list({
    String? role,
    bool? active,
    String q = '',
    int limit = 20,
    int offset = 0,
  }) async => parseOperatorPage(
    await _get('/admins', {
      'role': ?role,
      if (active != null) 'active': '$active',
      if (q.isNotEmpty) 'q': q,
      'limit': '$limit',
      'offset': '$offset',
    }),
  );

  @override
  Future<String> exportCsv({String? role, bool? active, String q = ''}) async {
    final res = await send(
      () => _req('GET', '/admins/export', {
        'role': ?role,
        if (active != null) 'active': '$active',
        if (q.isNotEmpty) 'q': q,
      }),
    ).timeout(timeout);
    if (res.statusCode != 200) throw ControlApiException(res.statusCode, 'http_${res.statusCode}');
    return utf8.decode(res.bodyBytes);
  }

  @override
  Future<Operator> invite({
    required String subject,
    required String displayName,
    required String role,
  }) async => parseOperator(
    await _write('POST', '/admins', {
      'subject': subject.trim(),
      'displayName': displayName.trim(),
      'role': role,
    }),
  );

  @override
  Future<Operator> changeRole(
    String subject,
    String role, {
    String? reason,
  }) async => parseOperator(
    await _write('PUT', '/admins/${Uri.encodeComponent(subject)}/role', {
      'role': role,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    }),
  );

  @override
  Future<Operator> deactivate(
    String subject, {
    String? reason,
  }) async => parseOperator(
    await _write('POST', '/admins/${Uri.encodeComponent(subject)}/deactivate', {
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    }),
  );

  @override
  Future<Operator> activate(
    String subject, {
    String? reason,
  }) async => parseOperator(
    await _write('POST', '/admins/${Uri.encodeComponent(subject)}/activate', {
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    }),
  );

  @override
  Future<ConfigurationPage> configurationLog({String? actor, String? resourceId, int limit = 50, int offset = 0}) async =>
      parseConfigurationPage(
        await _get('/configuration-log', {
          if (actor != null && actor.isNotEmpty) 'actor': actor,
          if (resourceId != null && resourceId.isNotEmpty) 'resourceId': resourceId,
          'limit': '$limit',
          'offset': '$offset',
        }),
      );

  @override
  Future<AuditPage> auditLog({
    String? actor,
    String? action,
    String? targetType,
    String? targetId,
    DateTime? from,
    DateTime? to,
    int limit = 50,
    int offset = 0,
  }) async => parseAuditPage(
    await _get('/audit-log', {
      if (actor != null && actor.isNotEmpty) 'actor': actor,
      if (action != null && action.isNotEmpty) 'action': action,
      if (targetType != null && targetType.isNotEmpty) 'targetType': targetType,
      if (targetId != null && targetId.isNotEmpty) 'targetId': targetId,
      if (from != null) 'from': from.toUtc().toIso8601String(),
      if (to != null) 'to': to.toUtc().toIso8601String(),
      'limit': '$limit',
      'offset': '$offset',
    }),
  );
}
