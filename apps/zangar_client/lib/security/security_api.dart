import '../booking/booking_transport.dart' show BookingApiException;
import '../booking/models.dart' show ContractUnavailable;

/// Names of the ZANGAR apps behind a session; other Identity clients are internal and are not shown.
List<String> appNames(List<String> clients) => [
      for (final c in clients)
        ?const {'zangar-client': 'ZANGAR', 'zangar-business': 'ZANGAR Business', 'zangar-pro': 'ZANGAR Pro', 'zangar-control': 'ZANGAR Control'}[c],
    ];

/// One active Identity session of the signed-in user, as the server returns it.
class SecuritySession {
  const SecuritySession({required this.id, this.ipAddress, this.startedAt, this.lastAccessAt, required this.clients, required this.current});
  final String id;
  final String? ipAddress;
  final DateTime? startedAt;
  final DateTime? lastAccessAt;
  final List<String> clients;
  final bool current;

  factory SecuritySession.fromJson(Map<String, dynamic> j) => SecuritySession(
        id: j['id'] as String,
        ipAddress: j['ipAddress'] as String?,
        startedAt: _time(j['startedAt'] as String?),
        lastAccessAt: _time(j['lastAccessAt'] as String?),
        clients: switch (j['clients']) {
          final List<dynamic> list => [for (final c in list) c as String],
          final Map<dynamic, dynamic> map => [for (final v in map.values) v as String], // {internal uuid: client id}
          _ => const <String>[],
        },
        current: j['current'] as bool? ?? false,
      );

  static DateTime? _time(String? v) => v == null ? null : DateTime.tryParse(v)?.toLocal();
}

/// One sign-in credential of the signed-in user (metadata only, never key material).
class SecurityCredential {
  const SecurityCredential({required this.id, required this.type, this.label, this.createdAt});
  final String id;
  final String type; // password (phone OTP backing), webauthn-passwordless (passkey), ...
  final String? label;
  final DateTime? createdAt;

  bool get isPassword => type == 'password';
  bool get isPasskey => type == 'webauthn-passwordless';

  factory SecurityCredential.fromJson(Map<String, dynamic> j) => SecurityCredential(
        id: j['id'] as String,
        type: j['type'] as String,
        label: j['label'] as String?,
        createdAt: j['createdAt'] == null ? null : DateTime.tryParse(j['createdAt'] as String)?.toLocal(),
      );
}

/// The Identity account seam for the security screens (Home Services `GET /api/v1/me/security/*`, API 1.33.0).
/// Transport is replaceable: the lane-D design note prefers an Identity SPI resource; the screens depend only
/// on this interface. A 503 `identity_admin_not_configured` is surfaced as [SecurityUnavailable] — honest
/// "not set up" state, never invented sessions.
abstract interface class SecurityApi {
  Future<List<SecuritySession>> sessions();
  Future<void> deleteSession(String sessionId);
  Future<void> deleteOtherSessions();
  Future<List<SecurityCredential>> credentials();
  Future<void> deleteCredential(String credentialId);
}

/// The Identity admin seam is not provisioned on this environment yet.
class SecurityUnavailable implements Exception {
  const SecurityUnavailable();
}

bool isSecurityUnavailable(Object e) => e is BookingApiException && e.status == 503 && e.code == 'identity_admin_not_configured';

class NotConnectedSecurityApi implements SecurityApi {
  const NotConnectedSecurityApi();
  static const _e = ContractUnavailable('no security API in this environment');

  @override
  Future<List<SecuritySession>> sessions() async => throw _e;
  @override
  Future<void> deleteSession(String sessionId) async => throw _e;
  @override
  Future<void> deleteOtherSessions() async => throw _e;
  @override
  Future<List<SecurityCredential>> credentials() async => throw _e;
  @override
  Future<void> deleteCredential(String credentialId) async => throw _e;
}
