import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:zangar_identity/zangar_identity.dart';

enum BizAuthPhase { restoring, signedOut, signingIn, signedIn, cancelled, failed, sessionExpired }

/// Sign-in with the shared Identity SDK (system browser, PKCE). No OIDC logic of its own.
class BizAuth extends ChangeNotifier {
  BizAuth({required this.session}) {
    _sub = session.events.listen((e) {
      if (e == IdentityEvent.sessionExpired) _set(BizAuthPhase.sessionExpired);
    });
  }

  final IdentitySession session;
  StreamSubscription<IdentityEvent>? _sub;
  BizAuthPhase _phase = BizAuthPhase.restoring;
  String? lastError;

  BizAuthPhase get phase => _phase;

  void _set(BizAuthPhase p) {
    _phase = p;
    notifyListeners();
  }

  /// Restores the stored session without network.
  Future<void> bootstrap() async => _set(await session.restore() ? BizAuthPhase.signedIn : BizAuthPhase.signedOut);

  Future<void> signIn() async {
    if (_phase == BizAuthPhase.signingIn) return;
    _set(BizAuthPhase.signingIn);
    try {
      await session.login();
      _set(BizAuthPhase.signedIn);
    } on LoginCancelledException {
      _set(BizAuthPhase.cancelled);
    } catch (e) {
      lastError = e.runtimeType.toString(); // never the message: it could carry URLs or codes
      _set(BizAuthPhase.failed);
    }
  }

  /// The in-app phone + SMS sign-in finished: the session already holds the tokens.
  Future<void> completeNative() async => _set(BizAuthPhase.signedIn);

  Future<void> signOut() async {
    await session.logout();
    _set(BizAuthPhase.signedOut);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
