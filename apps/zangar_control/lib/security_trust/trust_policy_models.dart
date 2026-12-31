import 'trust_wire.dart';

/// Versioned security policies as the server returns them.
class PolicySummary {
  const PolicySummary({required this.key, required this.latestVersion, this.inForceVersion, this.inForceTitle, this.pendingVersion});
  final String key;
  final int latestVersion;
  final int? inForceVersion;
  final String? inForceTitle;
  final int? pendingVersion;

  static PolicySummary fromJson(Json j) => PolicySummary(
    key: j['key'] as String,
    latestVersion: j['latestVersion'] as int,
    inForceVersion: j['inForceVersion'] as int?,
    inForceTitle: j['inForceTitle'] as String?,
    pendingVersion: j['pendingVersion'] as int?,
  );
}

class PolicyVersion {
  const PolicyVersion({
    required this.version,
    required this.title,
    required this.body,
    required this.reason,
    required this.author,
    required this.createdAt,
    required this.status,
    this.inForce = false,
    this.restoredFrom,
    this.decidedBy,
    this.decidedAt,
    this.decisionReason,
  });
  final int version;
  final String title, body, reason, author, status;
  final DateTime createdAt;
  final bool inForce;
  final int? restoredFrom;
  final String? decidedBy, decisionReason;
  final DateTime? decidedAt;

  static PolicyVersion fromJson(Json j) => PolicyVersion(
    version: j['version'] as int,
    title: j['title'] as String,
    body: j['body'] as String,
    reason: j['reason'] as String,
    author: j['author'] as String,
    createdAt: jsonTime(j['createdAt']),
    status: j['status'] as String,
    inForce: j['inForce'] as bool,
    restoredFrom: j['restoredFrom'] as int?,
    decidedBy: j['decidedBy'] as String?,
    decidedAt: j['decidedAt'] == null ? null : jsonTime(j['decidedAt']),
    decisionReason: j['decisionReason'] as String?,
  );
}

/// Versions of one policy, newest first.
class PolicyDetail {
  const PolicyDetail(this.key, this.versions);
  final String key;
  final List<PolicyVersion> versions;

  int get latestVersion => versions.isEmpty ? 0 : versions.first.version;
  bool get hasPending => versions.isNotEmpty && versions.first.status == 'PENDING';

  static PolicyDetail fromJson(Json j) =>
      PolicyDetail(j['key'] as String, [for (final v in jsonList(j['versions'])) PolicyVersion.fromJson(v)]);
}
