import 'package:flutter/foundation.dart';

import '../account/account_api.dart';

/// The signed-in user's name parts, as the server holds them (surname optional, API 1.39.0).
typedef ProfileName = ({String? displayName, String? surname});

/// Server side of the profile (implemented by the Home Services HTTP backend, `/api/v1/me/profile`).
abstract interface class ProfileApi {
  Future<ProfileName> getName();
  Future<ProfileName> putName(String displayName, String? surname);
}

/// The signed-in user's name. The server is the only store: nothing is kept on the phone, so there is nothing to wipe on sign-out
/// other than this in-memory value.
class UserProfile extends ChangeNotifier {
  UserProfile({this._remote, this._account});

  static const maxLength = 60;

  final ProfileApi? _remote;
  final AccountApi? _account;
  String? _phone;
  String? _avatarUrl;
  String? _name;
  String? _surname;
  bool _loading = false;
  bool _failed = false;
  bool _loaded = false;
  // An outstanding request belongs only to the session that started it.
  int _session = 0;

  String? get displayName => _name;
  String? get surname => _surname;

  /// "Имя Фамилия" when both parts are set, else whichever part exists.
  String? get fullName => [_name, _surname].where((p) => p != null && p.isNotEmpty).join(' ');

  /// Verified phone number and photo; null until loaded or when the account has none.
  String? get phone => _phone;
  String? get avatarUrl => _avatarUrl;

  bool get loading => _loading;
  bool get loadFailed => _failed;
  bool get loaded => _loaded;

  /// True once a load finished and the user has no name yet (the completion form should open itself).
  /// A remote-less profile (tests) never loads, so it never triggers the auto-open.
  bool get needsCompletion => _loaded && !_loading && !_failed && _name == null;

  Future<void> load() async {
    final remote = _remote;
    if (remote == null || _loading) return;
    final session = _session;
    _loading = true;
    notifyListeners();
    try {
      final name = await remote.getName();
      if (session != _session) return;
      _name = name.displayName;
      _surname = name.surname;
      _loaded = true;
      _failed = false;
      await reloadDetails();
    } on Object {
      if (session == _session) _failed = true;
    } finally {
      if (session == _session) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Phone and photo are secondary: a failure keeps what is shown and never fails the profile.
  Future<void> reloadDetails() async {
    final account = _account;
    if (account == null) return;
    final session = _session;
    try {
      final d = await account.profileDetails();
      if (session != _session) return;
      _phone = d.phone;
      _avatarUrl = d.avatarUrl;
      notifyListeners();
    } on Object {
      // Kept as they are.
    }
  }

  /// Returns false when the name is empty/too long (or surname too long) or the server could not be reached;
  /// the shown name changes only after the server accepted it. A blank surname keeps the stored one server-side.
  Future<bool> save(String name, {String? surname}) async {
    final clean = name.trim();
    final cleanSurname = surname?.trim();
    if (clean.isEmpty || clean.length > maxLength) return false;
    if (cleanSurname != null && cleanSurname.length > maxLength) return false;
    final remote = _remote;
    try {
      if (remote == null) {
        _name = clean;
        if (cleanSurname != null && cleanSurname.isNotEmpty) _surname = cleanSurname;
      } else {
        final session = _session;
        final saved = await remote.putName(clean, cleanSurname);
        if (session != _session) return false;
        _name = saved.displayName;
        _surname = saved.surname;
      }
    } on Object {
      return false;
    }
    notifyListeners();
    return true;
  }

  void clear() {
    _session++;
    _loading = false;
    _name = null;
    _surname = null;
    _phone = null;
    _avatarUrl = null;
    _loaded = false;
    _failed = false;
    notifyListeners();
  }
}
