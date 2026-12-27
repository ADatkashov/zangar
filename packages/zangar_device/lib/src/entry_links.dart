import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:zangar_app_lock/zangar_app_lock.dart';
import 'package:zangar_identity/zangar_identity.dart';

/// The only local route is the explicit launcher shortcut. Authentication
/// callbacks, parameters and arbitrary redirects must never enter this router.
Uri? deviceDestination(Uri uri, String role, String host) {
  if (!const {'client', 'business', 'pro', 'control'}.contains(role)) return null;
  if (uri.hasQuery || uri.hasFragment || uri.userInfo.isNotEmpty || uri.hasPort) return null;
  if (role != 'control' && uri.toString() == '/$role/inbox') return uri;
  if (uri.scheme != 'https' || host.isEmpty || host != uri.host || uri.toString().contains('%')) return null;
  final parts = uri.pathSegments;
  if (parts.length < 2 || parts.first != role) return null;
  if (parts.length == 2) return parts.last == (role == 'control' ? 'support' : 'inbox') ? uri : null;
  if (parts.length != 3 || !RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(parts.last)) return null;
  if (parts[1] == 'orders') return uri;
  if (role == 'control' && const {'disputes', 'applications'}.contains(parts[1])) return uri;
  return null;
}

String? destinationBooking(Uri uri) => uri.pathSegments.length == 3 ? uri.pathSegments.last : null;

/// Register before WidgetsApp. Web routing and OIDC keep their own handlers.
void Function()? installDeviceLinks({
  required String role,
  required AppLock? lock,
  required Listenable auth,
  required bool Function() signedIn,
  required void Function(Uri) open,
  required String host,
  VoidCallback? signIn,
}) {
  if (kIsWeb || lock == null) return null;
  final binding = WidgetsBinding.instance;
  final routes = _DeviceLinks(role, host, lock, signedIn, open, signIn);
  binding.addObserver(routes);
  auth.addListener(routes.changed);
  lock.addListener(routes.changed);
  final initial = Uri.tryParse(binding.platformDispatcher.defaultRouteName);
  if (initial != null) routes.receive(initial);
  return () {
    routes.disposed = true;
    binding.removeObserver(routes);
    auth.removeListener(routes.changed);
    lock.removeListener(routes.changed);
  };
}

class _DeviceLinks with WidgetsBindingObserver {
  _DeviceLinks(this.role, this.host, this.lock, this.signedIn, this.open, this.signIn);
  final String role;
  final String host;
  final AppLock lock;
  final bool Function() signedIn;
  final void Function(Uri) open;
  final VoidCallback? signIn;
  bool disposed = false;
  bool _scheduled = false;
  bool _requestedSignIn = false;
  bool _wasSignedIn = false;
  Uri? _pending;
  DateTime? _received;
  String? _last;

  @override
  Future<bool> didPushRouteInformation(RouteInformation info) async {
    receive(info.uri);
    return true;
  }

  void receive(Uri uri) {
    final target = deviceDestination(uri, role, host);
    if (target == null) return;
    final now = DateTime.now();
    if (_last == target.path && now.difference(_received!) < const Duration(seconds: 1)) return;
    _last = target.path;
    _pending = target;
    _requestedSignIn = false;
    _received = now;
    changed();
  }

  void changed() {
    final authenticated = signedIn();
    if (_wasSignedIn && !authenticated) _pending = null;
    _wasSignedIn = authenticated;
    if (_scheduled || _pending == null || disposed) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (disposed || lock.locked || _pending == null) return;
      if (DateTime.now().difference(_received!) > const Duration(minutes: 5)) {
        _pending = null;
        return;
      }
      if (!signedIn()) {
        if (!_requestedSignIn && lock.session.state != AuthState.unknown) {
          _requestedSignIn = true;
          signIn?.call();
        }
        return;
      }
      final target = _pending!;
      _pending = null;
      open(target);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}
