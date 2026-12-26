import 'package:http/http.dart' as http;

import '../disputes/disputes_api.dart';
import '../net/control_timeouts.dart';

/// One of the signed-in operator's own Identity sessions (slot 109 session part).
class AccountSession {
  const AccountSession({
    required this.id,
    this.ipAddress = '',
    this.startedAt,
    this.lastAccessAt,
    this.clients = const [],
    this.current = false,
  });
  final String id;
  final String ipAddress;
  final DateTime? startedAt;
  final DateTime? lastAccessAt;
  final List<String> clients;
  final bool current;
}

/// Metadata of one of the signed-in operator's credentials (never credential data).
class AccountCredential {
  const AccountCredential({required this.id, required this.type, this.label = '', this.createdAt});
  final String id;
  final String type; // password-type backs sign-in and is protected server-side
  final String label;
  final DateTime? createdAt;
}

/// The caller's own account security via the existing /me/security endpoints
/// (subject always comes from the token; the server also accepts ROLE_control).
abstract class AccountSecurityApi {
  Future<List<AccountSession>> sessions();
  Future<void> revokeSession(String id);
  Future<void> revokeOtherSessions();
  Future<List<AccountCredential>> credentials();
  Future<void> deleteCredential(String id);
}

class HttpAccountSecurityApi implements AccountSecurityApi {
  HttpAccountSecurityApi({required this.baseUrl, required this.send, this.timeout = ControlTimeouts.coldStart});
  final String baseUrl;
  final AuthorizedSend send;
  final Duration timeout;

  Future<Object?> _call(String method, String path) => controlJson(send, timeout, () {
        final r = http.Request(method, Uri.parse('$baseUrl$path'))..headers['Accept'] = 'application/json';
        return r;
      });

  @override
  Future<List<AccountSession>> sessions() async => [
        for (final j in ((await _call('GET', '/api/v1/me/security/sessions')) as List<dynamic>).cast<Map<String, dynamic>>())
          AccountSession(
            id: j['id'] as String,
            ipAddress: (j['ipAddress'] as String?) ?? '',
            startedAt: j['startedAt'] == null ? null : HttpDisputesApi.wall(j['startedAt'] as String),
            lastAccessAt: j['lastAccessAt'] == null ? null : HttpDisputesApi.wall(j['lastAccessAt'] as String),
            clients: [for (final c in (j['clients'] as List<dynamic>? ?? const [])) c as String],
            current: (j['current'] as bool?) ?? false,
          ),
      ];

  @override
  Future<void> revokeSession(String id) async {
    await _call('DELETE', '/api/v1/me/security/sessions/$id');
  }

  @override
  Future<void> revokeOtherSessions() async {
    await _call('DELETE', '/api/v1/me/security/sessions');
  }

  @override
  Future<List<AccountCredential>> credentials() async => [
        for (final j in ((await _call('GET', '/api/v1/me/security/credentials')) as List<dynamic>).cast<Map<String, dynamic>>())
          AccountCredential(
            id: j['id'] as String,
            type: j['type'] as String,
            label: (j['label'] as String?) ?? '',
            createdAt: j['createdAt'] == null ? null : HttpDisputesApi.wall(j['createdAt'] as String),
          ),
      ];

  @override
  Future<void> deleteCredential(String id) async {
    await _call('DELETE', '/api/v1/me/security/credentials/$id');
  }
}
