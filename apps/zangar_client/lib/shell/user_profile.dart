import 'package:flutter/foundation.dart';

/// Server side of the profile (implemented by the Home Services HTTP backend, `/api/v1/me/profile`).
abstract interface class ProfileApi {
  /// The display name, or null until the user sets one.
  Future<String?> getDisplayName();
  Future<String> putDisplayName(String name);
}

/// The signed-in user's display name. The server is the only store: nothing is kept on the phone, so there is nothing to wipe on sign-out
/// other than this in-memory value.
class UserProfile extends ChangeNotifier {
  UserProfile({this._remote});

  static const maxLength = 60;

  final ProfileApi? _remote;
  String? _name;
  bool _loading = false;
  bool _failed = false;

  String? get displayName => _name;
  bool get loading => _loading;
  bool get loadFailed => _failed;

  Future<void> load() async {
    final remote = _remote;
    if (remote == null || _loading) return;
    _loading = true;
    notifyListeners();
    try {
      _name = await remote.getDisplayName();
      _failed = false;
    } on Object {
      _failed = true;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Returns false when the name is empty/too long or the server could not be reached; the shown name changes only after the server accepted it.
  Future<bool> save(String name) async {
    final clean = name.trim();
    if (clean.isEmpty || clean.length > maxLength) return false;
    final remote = _remote;
    try {
      _name = remote == null ? clean : await remote.putDisplayName(clean);
    } on Object {
      return false;
    }
    notifyListeners();
    return true;
  }

  void clear() {
    _name = null;
    _failed = false;
    notifyListeners();
  }
}
