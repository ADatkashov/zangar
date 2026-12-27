import 'package:zangar_observability/zangar_observability.dart' as obs;
import 'package:http/http.dart' as http;
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

/// The app's one realtime channel (ADR-021), on the signed-in session's token. Null without a service URL:
/// the app then behaves as before, on its own polling and push.
RealtimeClient? proRealtime(IdentitySession session, String serviceUrl, {RealtimeSocket Function()? socket}) =>
    serviceUrl.isEmpty
    ? null
    : RealtimeClient(
        RealtimeConfig.forService(
          serviceUrl,
          observer: (kind, elapsed) => obs.Diagnostics.realtime(kind.name, elapsed),
          replayPath: '/api/v1/realtime/events',
          token: session.accessToken,
          get: (url) => session.send(() => http.Request('GET', url)),
        ),
        socket: socket,
      );
