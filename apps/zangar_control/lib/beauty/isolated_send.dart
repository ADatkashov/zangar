import 'package:http/http.dart' as http;
import 'package:zangar_beauty_api/zangar_beauty_api.dart';

/// Sends with the operator's token like `IdentitySession.send`, but never ends the session: a 401 from a second
/// service (not deployed yet, wrong audience) is that direction's error and must not sign the operator out of the
/// console. The session itself is still refreshed by [token].
BeautySend isolatedSend(Future<String> Function() token, {http.Client? client}) {
  final transport = client ?? http.Client();
  return (build) async {
    final request = build()..headers['Authorization'] = 'Bearer ${await token()}';
    return http.Response.fromStream(await transport.send(request));
  };
}
