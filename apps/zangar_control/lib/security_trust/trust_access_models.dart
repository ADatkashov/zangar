import 'trust_wire.dart';

/// One operator role with the permissions the server enforces for it.
class RoleGrant {
  const RoleGrant(this.role, this.permissions);
  factory RoleGrant.fromJson(Json j) => RoleGrant(j['role'] as String, [...(j['permissions'] as List).cast<String>()]);
  final String role;
  final List<String> permissions;
}

/// A request to delete an account; the server holds no name or phone here.
class DeletionRequest {
  const DeletionRequest({required this.subject, required this.status, required this.requestedAt, required this.scheduledFor, this.lastAttemptAt, this.endedAt});

  factory DeletionRequest.fromJson(Json j) {
    DateTime? at(String key) => j[key] == null ? null : DateTime.parse(j[key] as String);
    return DeletionRequest(
      subject: j['subject'] as String,
      status: j['status'] as String,
      requestedAt: DateTime.parse(j['requestedAt'] as String),
      scheduledFor: DateTime.parse(j['scheduledFor'] as String),
      lastAttemptAt: at('lastAttemptAt'),
      endedAt: at('completedAt') ?? at('cancelledAt'),
    );
  }

  final String subject, status;
  final DateTime requestedAt, scheduledFor;
  final DateTime? lastAttemptAt, endedAt;
}

class DeletionPage {
  const DeletionPage({required this.executionEnabled, required this.total, required this.items});

  factory DeletionPage.fromJson(Json j) => DeletionPage(
    executionEnabled: j['executionEnabled'] as bool,
    total: j['total'] as int,
    items: [for (final r in (j['items'] as List).cast<Json>()) DeletionRequest.fromJson(r)],
  );

  final bool executionEnabled;
  final int total;
  final List<DeletionRequest> items;
}
