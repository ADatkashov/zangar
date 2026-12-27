import 'package:zangar_observability/zangar_observability.dart' as obs;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../auth/biz_auth.dart';
import '../config.dart';

/// The Business app's one realtime connection, on the existing session.
RealtimeClient businessRealtime(IdentitySession session, {String serviceUrl = AppConfig.homeServicesUrl}) => RealtimeClient(
  RealtimeConfig.forService(
    serviceUrl,
    observer: (kind, elapsed) => obs.Diagnostics.realtime(kind.name, elapsed),
    replayPath: '/api/v1/realtime/events',
    token: session.accessToken,
    get: (url) => session.send(() => http.Request('GET', url)..headers['Accept'] = 'application/json').timeout(AppConfig.requestTimeout),
  ),
);

/// Connects only while signed in (sign-out drops the previous person's connection and cursor); [onMembership] re-reads what the person may do when their role changes.
class BusinessRealtime extends StatelessWidget {
  const BusinessRealtime({super.key, required this.client, required this.auth, required this.onMembership, required this.child});
  final RealtimeClient? client;
  final BizAuth auth;
  final Future<void> Function() onMembership;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: auth,
    builder: (context, _) => RealtimeHost(
      client: client,
      signedIn: auth.phase == BizAuthPhase.signedIn,
      child: RealtimeRefresh(topics: const {RealtimeTopics.membership}, onRefresh: onMembership, child: child),
    ),
  );
}
