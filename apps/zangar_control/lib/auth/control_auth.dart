import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zangar_identity/zangar_identity.dart';

import 'web_session.dart';

enum ControlAuthPhase { restoring, signedOut, signingIn, signedIn, cancelled, failed, sessionExpired }

/// Sign-in with the shared Identity SDK (system browser, PKCE; Control adds password + TOTP on the Identity side). No OIDC logic of its own.
class ControlAuth extends ChangeNotifier {
  ControlAuth({required IdentitySession session, this.beforeSignOut}) : _native = session, _web = null {
    _sub = session.events.listen((e) {
      if (e == IdentityEvent.sessionExpired) _set(ControlAuthPhase.sessionExpired);
    });
  }

  ControlAuth.web(ControlWebSession web) : _native = null, _web = web, beforeSignOut = null {
    web.onExpired = () => _set(ControlAuthPhase.sessionExpired);
  }

  /// Runs before the tokens are wiped (push: revoke the device while the session can still authenticate it). Never blocks sign-out.
  final Future<void> Function()? beforeSignOut;

  final IdentitySession? _native;
  final ControlWebSession? _web;
  IdentitySession get session => _native!;
  bool get isWeb => _web != null;
  StreamSubscription<IdentityEvent>? _sub;
  ControlAuthPhase _phase = ControlAuthPhase.restoring;
  String? lastError;

  ControlAuthPhase get phase => _phase;

  void _set(ControlAuthPhase p) {
    _phase = p;
    notifyListeners();
  }

  Future<void> bootstrap() async {
    try {
      final restored = await (_web?.restore() ?? session.restore());
      _set(restored ? ControlAuthPhase.signedIn : ControlAuthPhase.signedOut);
    } catch (_) {
      _set(ControlAuthPhase.failed);
    }
  }

  Future<void> signIn() async {
    if (_phase == ControlAuthPhase.signingIn) return;
    _set(ControlAuthPhase.signingIn);
    try {
      if (_web != null) {
        _web.login();
        return;
      }
      await session.login();
      _set(ControlAuthPhase.signedIn);
    } on LoginCancelledException {
      _set(ControlAuthPhase.cancelled);
    } catch (e) {
      lastError = e.runtimeType.toString(); // never the message: it could carry URLs or codes
      _set(ControlAuthPhase.failed);
    }
  }

  /// The in-app phone + SMS sign-in finished: the session already holds the tokens.
  Future<void> completeNative() async => _set(ControlAuthPhase.signedIn);

  Future<void> signOut() async {
    try {
      await beforeSignOut?.call();
    } on Object {
      // Sign-out must always complete.
    }
    if (_web != null) {
      try {
        await _web.logout();
      } catch (_) {
        _set(ControlAuthPhase.failed);
        return;
      }
    } else {
      await session.logout();
    }
    _set(ControlAuthPhase.signedOut);
  }

  @override
  void dispose() {
    _web?.onExpired = null;
    _sub?.cancel();
    super.dispose();
  }
}
