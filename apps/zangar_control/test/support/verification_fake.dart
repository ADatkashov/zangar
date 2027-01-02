import 'package:zangar_control/disputes/models.dart';
import 'package:zangar_control/security_trust/trust_wire.dart';
import 'package:zangar_control/verification/verification_api.dart';

const _at = '2026-12-28T14:05:00+05:00';

Json verificationJson(String status, {String id = 'ver-1', String type = 'IDENTITY', int version = 2}) => {
  'id': id,
  'subjectType': type == 'IDENTITY' || type == 'QUALIFICATION' ? 'specialist' : 'company',
  'subjectId': 'sub-1',
  'subjectName': type == 'IDENTITY' ? 'Айдар Сериков' : 'ТОО «Чистый дом»',
  'partnerName': 'ТОО «Чистый дом»',
  'type': type,
  'status': status,
  'version': version,
  'previousId': null,
  'appealed': false,
  'provider': 'manual',
  'reason': null,
  'expiresAt': null,
  'submittedAt': _at,
  'decidedAt': null,
  'createdAt': _at,
};

/// In-memory server; errors are thrown as the real client would throw them.
class FakeVerification implements VerificationApi {
  final calls = <String>[];
  Object? readError;
  bool empty = false;
  String status = 'IN_REVIEW';
  String? reason;

  VerificationDetail _detail() => VerificationDetail.fromJson({
    'request': {...verificationJson(status), 'reason': reason},
    'documents': [
      {'id': 'doc-1', 'contentType': 'image/jpeg', 'sizeBytes': 204800, 'createdAt': _at},
    ],
    'history': [
      {'action': 'CREATED', 'reason': null, 'actorRole': 'pro', 'actorSubject': 'p-1', 'at': _at},
      {'action': 'SUBMITTED', 'reason': null, 'actorRole': 'pro', 'actorSubject': 'p-1', 'at': _at},
    ],
    'specialistVerified': status == 'APPROVED',
  });

  @override
  Future<TrustPage<Verification>> queue({String? status, String? subjectType, String? type, String? q, int limit = 20, int offset = 0}) async {
    calls.add('queue $status $subjectType $type $q');
    if (readError != null) throw readError!;
    final items = empty
        ? <Verification>[]
        : [
            Verification.fromJson(verificationJson(this.status)),
            Verification.fromJson(verificationJson('SUBMITTED', id: 'ver-2', type: 'BUSINESS_REGISTRATION')),
          ];
    return (total: items.length, items: items);
  }

  @override
  Future<VerificationDetail> request(String id) async => _detail();

  @override
  Future<String> documentUrl(String id, String documentId) async => throw const ControlApiException(503, 'storage_not_configured');

  @override
  Future<VerificationDetail> decide(String id, {required String action, required int version, String? reason, DateTime? expiresAt}) async {
    calls.add('decide $action $version $reason');
    status = switch (action) {
      'START' => 'IN_REVIEW',
      'APPROVE' => 'APPROVED',
      'REJECT' => 'REJECTED',
      _ => 'REVOKED',
    };
    this.reason = reason;
    return _detail();
  }
}
