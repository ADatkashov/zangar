import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:zangar_identity/zangar_identity.dart';

/// What the passkey screens need. [SessionPasskeys] is the real one, on the Identity SDK.
abstract interface class Passkeys {
  /// Whether this device has a screen lock or biometrics, without which it cannot hold a passkey.
  Future<bool> supported();
  Future<List<Passkey>> list();
  Future<PasskeyRegistration> add();
  /// False when the user closed the required re-authentication; nothing was removed.
  Future<bool> remove(String id);
  Future<bool> shouldOffer();
  Future<void> markOffered();

  /// Emits when the session ends, so an open passkey screen can close itself.
  Stream<void> get signedOut;
}

class SessionPasskeys implements Passkeys {
  SessionPasskeys(this.session, {Future<bool> Function()? deviceSupport}) : _deviceSupport = deviceSupport ?? _localAuth;

  final IdentitySession session;
  final Future<bool> Function() _deviceSupport;

  /// Only asks whether a lock exists. It never authenticates anyone: that is the passkey's job, checked by the server.
  static Future<bool> _localAuth() => LocalAuthentication().isDeviceSupported();

  @override
  Future<bool> supported() async {
    try {
      return await _deviceSupport();
    } on Object {
      return false;
    }
  }

  @override
  Future<List<Passkey>> list() => session.listPasskeys();
  @override
  Future<PasskeyRegistration> add() => session.addPasskey();
  @override
  Future<bool> remove(String id) => session.deletePasskey(id);
  @override
  Future<bool> shouldOffer() => session.shouldOfferPasskey();
  @override
  Future<void> markOffered() => session.markPasskeyOffered();
  @override
  Stream<void> get signedOut => session.states.where((s) => s != AuthState.authenticated);
}

/// The outcome of the last action, as a text key of the passkey strings.
enum PasskeyNotice { added, cancelled, failed, removeFailed, removeCancelled }

/// State of the passkey list and its two actions.
class PasskeysController extends ChangeNotifier {
  PasskeysController(this.passkeys);

  final Passkeys passkeys;
  List<Passkey> items = const [];
  bool loading = true;
  bool loadFailed = false;

  /// The server does not offer passkeys to this app.
  bool unavailable = false;
  bool supported = true;
  bool acting = false;
  PasskeyNotice? notice;
  bool _disposed = false;

  void _touch() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    loading = true;
    _touch();
    supported = await passkeys.supported();
    await _refresh();
    loading = false;
    _touch();
  }

  Future<void> _refresh() async {
    try {
      items = await passkeys.list();
      loadFailed = false;
      unavailable = false;
    } on PasskeyException catch (e) {
      unavailable = e.failure == PasskeyFailure.unavailable;
      loadFailed = !unavailable;
    } on Object {
      loadFailed = true;
    }
  }

  Future<PasskeyRegistration?> add() async {
    if (acting) return null;
    acting = true;
    notice = null;
    _touch();
    var result = PasskeyRegistration.failed;
    try {
      result = await passkeys.add();
    } on Object {
      // Network, browser or session trouble: SMS sign-in is unaffected, say so and let the user retry.
    }
    notice = switch (result) {
      PasskeyRegistration.registered => PasskeyNotice.added,
      PasskeyRegistration.cancelled => PasskeyNotice.cancelled,
      PasskeyRegistration.failed => PasskeyNotice.failed,
    };
    await _refresh();
    acting = false;
    _touch();
    return result;
  }

  Future<void> remove(String id) async {
    if (acting) return;
    acting = true;
    notice = null;
    _touch();
    try {
      if (!await passkeys.remove(id)) notice = PasskeyNotice.removeCancelled;
    } on Object {
      notice = PasskeyNotice.removeFailed;
    }
    await _refresh();
    acting = false;
    _touch();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
