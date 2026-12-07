import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zangar_identity/zangar_identity.dart';

enum ControlAuthPhase { restoring, signedOut, signingIn, signedIn, cancelled, failed, sessionExpired }

/// Sign-in with the shared Identity SDK (system browser, PKCE; Control adds password + TOTP on the Identity side). No OIDC logic of its own.
class ControlAuth extends ChangeNotifier {
  ControlAuth({required this.session}) {
    _sub = session.events.listen((e) {
      if (e == IdentityEvent.sessionExpired) _set(ControlAuthPhase.sessionExpired);
    });
  }

  final IdentitySession session;
  StreamSubscription<IdentityEvent>? _sub;
  ControlAuthPhase _phase = ControlAuthPhase.restoring;
  String? lastError;

  ControlAuthPhase get phase => _phase;

  void _set(ControlAuthPhase p) {
    _phase = p;
    notifyListeners();
  }

  /// Restores the stored session without network.
  Future<void> bootstrap() async => _set(await session.restore() ? ControlAuthPhase.signedIn : ControlAuthPhase.signedOut);

  Future<void> signIn() async {
    if (_phase == ControlAuthPhase.signingIn) return;
    _set(ControlAuthPhase.signingIn);
    try {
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
    await session.logout();
    _set(ControlAuthPhase.signedOut);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
