import 'package:http/http.dart' as http;

import '../booking/booking_transport.dart';
import 'security_api.dart';

class HttpSecurityApi implements SecurityApi {
  const HttpSecurityApi(this.transport);

  final BookingTransport transport;
  static const _base = '/api/v1/me/security';

  Future<List<T>> _list<T>(
    String resource,
    T Function(Map<String, dynamic>) decode,
  ) async {
    final items = await transport.json(
      () => transport.get(transport.uri('$_base/$resource')),
    ) as List<dynamic>;
    return items.cast<Map<String, dynamic>>().map(decode).toList();
  }

  Future<void> _delete(String resource) async {
    await transport.json(
      () =>
          http.Request('DELETE', transport.uri('$_base/$resource'))
            ..headers['Accept'] = 'application/json',
      ok: const {200, 204},
    );
  }

  @override
  Future<List<SecuritySession>> sessions() =>
      _list('sessions', SecuritySession.fromJson);

  @override
  Future<List<SecurityCredential>> credentials() =>
      _list('credentials', SecurityCredential.fromJson);

  @override
  Future<void> deleteSession(String sessionId) =>
      _delete('sessions/$sessionId');

  @override
  Future<void> deleteOtherSessions() => _delete('sessions');

  @override
  Future<void> deleteCredential(String credentialId) =>
      _delete('credentials/$credentialId');
}
