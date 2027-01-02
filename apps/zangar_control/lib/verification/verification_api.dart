import 'dart:convert';

import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';
import '../security_trust/trust_wire.dart';

const verificationStatuses = ['SUBMITTED', 'IN_REVIEW', 'APPROVED', 'REJECTED', 'REVOKED', 'EXPIRED', 'CANCELLED'];
const verificationSubjects = ['company', 'specialist'];
const verificationTypes = ['BUSINESS_REGISTRATION', 'LICENSE', 'IDENTITY', 'QUALIFICATION'];

DateTime? _time(Object? v) => v == null ? null : DateTime.parse(v as String);

class Verification {
  Verification.fromJson(Json j)
    : id = j['id'] as String,
      subjectType = j['subjectType'] as String,
      subjectName = j['subjectName'] as String,
      partnerName = j['partnerName'] as String,
      type = j['type'] as String,
      status = j['status'] as String,
      version = j['version'] as int,
      appealed = j['appealed'] as bool,
      resubmission = j['previousId'] != null,
      reason = j['reason'] as String?,
      expiresAt = _time(j['expiresAt']),
      submittedAt = _time(j['submittedAt']),
      decidedAt = _time(j['decidedAt']);

  final String id, subjectType, subjectName, partnerName, type, status;
  final int version;
  final bool appealed, resubmission;
  final String? reason;
  final DateTime? expiresAt, submittedAt, decidedAt;
}

typedef VerificationDocument = ({String id, int sizeBytes, DateTime createdAt});
typedef VerificationEntry = ({String action, String? reason, String role, String? actor, DateTime at});

class VerificationDetail {
  VerificationDetail.fromJson(Json j)
    : request = Verification.fromJson(j['request'] as Json),
      documents = [
        for (final d in jsonList(j['documents'])) (id: d['id'] as String, sizeBytes: d['sizeBytes'] as int, createdAt: jsonTime(d['createdAt'])),
      ],
      history = [
        for (final e in jsonList(j['history']))
          (
            action: e['action'] as String,
            reason: e['reason'] as String?,
            role: e['actorRole'] as String,
            actor: e['actorSubject'] as String?,
            at: jsonTime(e['at']),
          ),
      ],
      specialistVerified = j['specialistVerified'] as bool?;

  final Verification request;
  final List<VerificationDocument> documents;
  final List<VerificationEntry> history;

  /// The badge clients currently see; null for a company.
  final bool? specialistVerified;
}

/// The verification queue of Control. Reads need VERIFICATION_READ, documents and decisions VERIFICATION_MANAGE.
abstract interface class VerificationApi {
  Future<TrustPage<Verification>> queue({String? status, String? subjectType, String? type, String? q, int limit = 20, int offset = 0});
  Future<VerificationDetail> request(String id);

  /// A short-lived link to one private document.
  Future<String> documentUrl(String id, String documentId);
  Future<VerificationDetail> decide(String id, {required String action, required int version, String? reason, DateTime? expiresAt});
}

class HttpVerificationApi implements VerificationApi {
  HttpVerificationApi({required this.baseUrl, required this.send, this.timeout = ControlTimeouts.standard});

  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Json> _call(String method, String path, {Map<String, String>? query, Map<String, Object?>? body}) async {
    final uri = Uri.parse('$baseUrl/api/v1/control/verifications$path').replace(queryParameters: query);
    return (await controlJson(send, timeout, () {
          final request = http.Request(method, uri)..headers['Accept'] = 'application/json';
          if (body != null) {
            request
              ..headers['Content-Type'] = 'application/json'
              ..body = jsonEncode(body);
          }
          return request;
        }))!
        as Json;
  }

  String _id(String id) => '/${Uri.encodeComponent(id)}';

  @override
  Future<TrustPage<Verification>> queue({String? status, String? subjectType, String? type, String? q, int limit = 20, int offset = 0}) async =>
      parseTrustPage(
        await _call(
          'GET',
          '',
          query: {
            'status': ?status,
            'subjectType': ?subjectType,
            'type': ?type,
            if (q != null && q.isNotEmpty) 'q': q,
            'limit': '$limit',
            'offset': '$offset',
          },
        ),
        Verification.fromJson,
      );

  @override
  Future<VerificationDetail> request(String id) async => VerificationDetail.fromJson(await _call('GET', _id(id)));

  @override
  Future<String> documentUrl(String id, String documentId) async =>
      (await _call('GET', '${_id(id)}/documents/${Uri.encodeComponent(documentId)}/view'))['url'] as String;

  @override
  Future<VerificationDetail> decide(String id, {required String action, required int version, String? reason, DateTime? expiresAt}) async =>
      VerificationDetail.fromJson(
        await _call(
          'POST',
          '${_id(id)}/decision',
          body: {'action': action, 'version': version, 'reason': ?reason, 'expiresAt': ?expiresAt?.toUtc().toIso8601String()},
        ),
      );
}
