import 'package:http/http.dart' as http;
import 'package:zangar_realtime/zangar_realtime.dart' show isRealtimeRefresh;
import '../net/control_timeouts.dart';

/// The browser only talks to the same-origin Control BFF (ADR-007).
/// The OAuth client and its tokens stay on the server.
class ControlWebSession {
  ControlWebSession(this.origin, this.navigate, {http.Client? client}) : _http = client ?? http.Client() {
    if (origin.scheme != 'https' && !(origin.scheme == 'http' && ['localhost', '127.0.0.1'].contains(origin.host))) {
      throw ArgumentError('Control Web requires HTTPS');
    }
  }

  final Uri origin;
  final void Function(String) navigate;
  final http.Client _http;
  String? _csrf;
  void Function()? onExpired;

  Future<bool> restore() async {
    final result = await _http
        .get(origin.resolve('/control/session'), headers: {'Accept': 'application/json'})
        .timeout(ControlTimeouts.session);
    if (result.statusCode == 401 && origin.queryParameters['login'] != 'failed') {
      _csrf = null;
      return false;
    }
    final token = result.headers.entries.where((h) => h.key.toLowerCase() == 'x-csrf-token').firstOrNull?.value;
    if (result.statusCode != 200 || token == null || token.isEmpty) {
      throw StateError('Control session unavailable');
    }
    _csrf = token;
    return true;
  }

  void login() => navigate(origin.resolve('/oauth2/authorization/control').toString());

  Future<http.Response> send(http.BaseRequest Function() build) async {
    final request = build();
    final csrf = _csrf;
    if (csrf == null || request.url.origin != origin.origin || !request.url.path.startsWith('/api/v1/')) {
      throw StateError('Invalid Control request');
    }
    request.headers['X-CSRF-TOKEN'] = csrf;
    // Reloads nobody asked for must not keep an unattended console signed in.
    if (isRealtimeRefresh) request.headers['X-Zangar-Background'] = '1';
    final response = await http.Response.fromStream(await _http.send(request));
    if (response.statusCode == 401 && csrf == _csrf) {
      _csrf = null;
      onExpired?.call();
    }
    return response;
  }

  Future<void> logout() async {
    final csrf = _csrf;
    if (csrf == null) return;
    final result = await _http
        .post(origin.resolve('/logout'), headers: {'X-CSRF-TOKEN': csrf})
        .timeout(ControlTimeouts.session);
    if (result.statusCode != 204 && result.statusCode != 401) throw StateError('Sign out failed');
    _csrf = null;
  }
}
