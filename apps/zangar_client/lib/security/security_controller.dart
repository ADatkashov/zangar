import 'package:flutter/foundation.dart';

import 'security_api.dart';

/// State of the security screens: the caller's Identity sessions and credentials, loaded from the server
/// seam. A 503 (seam not provisioned) is its own honest state, distinct from a load failure.
class SecurityController extends ChangeNotifier {
  SecurityController(this._api);

  final SecurityApi _api;

  List<SecuritySession> sessions = const [];
  List<SecurityCredential> credentials = const [];
  bool loading = true;
  bool failed = false;
  bool unavailable = false;
  bool acting = false;
  bool _disposed = false;
  int _seq = 0;

  bool get hasPasskey => credentials.any((c) => c.isPasskey);

  void _touch() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    final seq = ++_seq;
    loading = true;
    _touch();
    try {
      final results = await Future.wait([_api.sessions(), _api.credentials()]);
      if (_disposed || seq != _seq) return;
      sessions = results[0] as List<SecuritySession>;
      credentials = results[1] as List<SecurityCredential>;
      failed = false;
      unavailable = false;
    } on Object catch (e) {
      if (_disposed || seq != _seq) return;
      unavailable = isSecurityUnavailable(e);
      failed = !unavailable;
    }
    loading = false;
    _touch();
  }

  /// Ends one session. Returns false when the server refused (the list is then reloaded to converge).
  Future<bool> terminateSession(String sessionId) async {
    if (acting) return false;
    acting = true;
    _touch();
    try {
      await _api.deleteSession(sessionId);
      sessions = sessions.where((s) => s.id != sessionId).toList();
      return true;
    } on Object catch (e) {
      if (isSecurityUnavailable(e)) unavailable = true;
      await load();
      return false;
    } finally {
      acting = false;
      _touch();
    }
  }

  Future<bool> terminateOthers() async {
    if (acting) return false;
    acting = true;
    _touch();
    try {
      await _api.deleteOtherSessions();
      sessions = sessions.where((s) => s.current).toList();
      return true;
    } on Object catch (e) {
      if (isSecurityUnavailable(e)) unavailable = true;
      await load();
      return false;
    } finally {
      acting = false;
      _touch();
    }
  }

  Future<bool> removeCredential(String credentialId) async {
    if (acting) return false;
    acting = true;
    _touch();
    try {
      await _api.deleteCredential(credentialId);
      credentials = credentials.where((c) => c.id != credentialId).toList();
      return true;
    } on Object catch (e) {
      if (isSecurityUnavailable(e)) unavailable = true;
      await load();
      return false;
    } finally {
      acting = false;
      _touch();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
