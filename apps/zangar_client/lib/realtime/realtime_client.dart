import 'package:zangar_observability/zangar_observability.dart' as obs;
import 'package:http/http.dart' as http;
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

/// The app's one realtime connection (ADR-021). Null in a build without a service URL.
///
/// Token and replay GET go through the same Identity session as every other request. While the biometric lock
/// is closed the stored session is not used.
RealtimeClient? createRealtimeClient({
  required String serviceUrl,
  required IdentitySession session,
  AppLock? lock,
}) {
  if (serviceUrl.isEmpty) return null;
  void requireUnlocked() {
    if (lock?.locked ?? false) throw StateError('locked');
  }

  return RealtimeClient(
    RealtimeConfig.forService(
      serviceUrl,
      observer: (kind, elapsed) => obs.Diagnostics.realtime(kind.name, elapsed),
      replayPath: '/api/v1/realtime/events',
      token: ({bool forceRefresh = false}) async {
        requireUnlocked();
        return session.accessToken(forceRefresh: forceRefresh);
      },
      get: (url) async {
        requireUnlocked();
        return session.send(() => http.Request('GET', url)..headers['Accept'] = 'application/json').timeout(const Duration(seconds: 30));
      },
    ),
  );
}
