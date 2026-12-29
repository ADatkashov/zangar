import 'package:zangar_observability/zangar_observability.dart' as obs;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../admin/access.dart';
import '../auth/control_auth.dart';
import '../disputes/disputes_api.dart' show AuthorizedSend;

const _replayPath = '/api/v1/control/realtime/events';

/// The app's one connection. On the web [serviceUrl] is the console's own origin and [token] is null: the BFF adds the
/// operator's token. The Android build connects to Home Services with its own session.
RealtimeClient controlRealtimeClient({required String serviceUrl, required AuthorizedSend send, RealtimeToken? token}) =>
    RealtimeClient(
      RealtimeConfig.forService(
        serviceUrl,
        observer: (kind, elapsed) => obs.Diagnostics.realtime(kind.name, elapsed),
        replayPath: _replayPath,
        token: token,
        get: (url) => send(() => http.Request('GET', url)),
      ),
    );

/// Connected only while an operator is signed in; a different operator starts from nothing.
class ControlRealtimeHost extends StatelessWidget {
  const ControlRealtimeHost({super.key, required this.client, required this.auth, this.access, required this.child});

  final RealtimeClient? client;
  final ControlAuth auth;
  final ControlAccess? access;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([auth, ?access]),
    child: child,
    builder: (context, child) => RealtimeHost(
      client: client,
      signedIn: auth.phase == ControlAuthPhase.signedIn && access?.loading != true,
      userKey: access?.me?.subject,
      child: child!,
    ),
  );
}
