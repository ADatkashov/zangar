import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zangar_identity/zangar_identity.dart';

enum ProAuthPhase { restoring, signedOut, signingIn, signedIn, cancelled, failed, sessionExpired }

/// Sign-in with the shared Identity SDK (system browser, PKCE). No OIDC logic of its own.
class ProAuth extends ChangeNotifier {
  ProAuth({required this.session, this.beforeSignOut}) {
    _sub = session.events.listen((e) {
      if (e == IdentityEvent.sessionExpired) _set(ProAuthPhase.sessionExpired);
    });
  }

  final IdentitySession session;

  /// Runs before the tokens are wiped (push: revoke the device while the session can still authenticate it). Never blocks sign-out.
  final Future<void> Function()? beforeSignOut;
  StreamSubscription<IdentityEvent>? _sub;
  ProAuthPhase _phase = ProAuthPhase.restoring;
  String? lastError;

  ProAuthPhase get phase => _phase;

  void _set(ProAuthPhase p) {
    _phase = p;
    notifyListeners();
  }

  /// Restores the stored session without network.
  Future<void> bootstrap() async => _set(await session.restore() ? ProAuthPhase.signedIn : ProAuthPhase.signedOut);

  Future<void> signIn() => _browserSignIn(session.login);

  /// Signs in with a passkey alone (no SMS): the system browser goes straight to the passkey.
  Future<void> signInWithPasskey() => _browserSignIn(session.loginWithPasskey);

  Future<void> _browserSignIn(Future<void> Function() login) async {
    if (_phase == ProAuthPhase.signingIn) return;
    _set(ProAuthPhase.signingIn);
    try {
      await login();
      _set(ProAuthPhase.signedIn);
    } on LoginCancelledException {
      _set(ProAuthPhase.cancelled);
    } catch (e) {
      lastError = e.runtimeType.toString(); // never the message: it could carry URLs or codes
      _set(ProAuthPhase.failed);
    }
  }

  /// The in-app phone + SMS sign-in finished: the session already holds the tokens.
  Future<void> completeNative() async => _set(ProAuthPhase.signedIn);

  Future<void> signOut() async {
    try {
      await beforeSignOut?.call();
    } on Object {
      // Sign-out must always complete.
    }
    await session.logout();
    _set(ProAuthPhase.signedOut);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
