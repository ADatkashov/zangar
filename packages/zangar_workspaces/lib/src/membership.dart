import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// [unknown] covers everything that is not a definite answer (offline, timeout, 5xx, expired token, other refusals);
/// it is never treated as [notMember].
enum Membership { member, notMember, unknown }

class MembershipResult {
  const MembershipResult(this.membership, {this.name});
  static const unknown = MembershipResult(Membership.unknown);
  static const notMember = MembershipResult(Membership.notMember);

  final Membership membership;

  /// The workspace's own name (salon, company) when the answer carries one.
  final String? name;
}

abstract interface class MembershipProbe {
  Future<MembershipResult> check();
}

/// Sends a request with the caller's access token (`IdentitySession.send`).
typedef WorkspaceSend = Future<http.Response> Function(http.BaseRequest Function() build);

/// `GET` of the domain's "who am I" endpoint: 200 is a member, a 403 with one of [notMemberCodes] is not.
class HttpMembershipProbe implements MembershipProbe {
  HttpMembershipProbe({
    required this.url,
    required this.send,
    this.notMemberCodes = const {'not_a_partner', 'not_a_specialist'},
    this.timeout = const Duration(seconds: 20),
  });

  final Uri url;
  final WorkspaceSend send;
  final Set<String> notMemberCodes;
  final Duration timeout;

  @override
  Future<MembershipResult> check() async {
    try {
      final response = await send(() => http.Request('GET', url)..headers['Accept'] = 'application/json').timeout(timeout);
      final body = _object(response);
      if (response.statusCode == 200 && body != null) return MembershipResult(Membership.member, name: body['name'] as String?);
      if (response.statusCode == 403 && notMemberCodes.contains(body?['code'])) return MembershipResult.notMember;
      return MembershipResult.unknown;
    } on Object {
      return MembershipResult.unknown;
    }
  }

  static Map<String, Object?>? _object(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return decoded is Map<String, Object?> ? decoded : null;
    } on FormatException {
      return null;
    }
  }
}
