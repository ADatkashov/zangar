/// Persistent store for the refresh token and session data. Production implementations MUST use the platform keystore
/// (Android Keystore / iOS Keychain, e.g. flutter_secure_storage). SharedPreferences or plain files are not acceptable.
abstract interface class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Tests only: keeps values in memory. Never ship this as the app's store.
class InMemoryStore implements SecureStore {
  final Map<String, String> _m = {};
  @override
  Future<String?> read(String key) async => _m[key];
  @override
  Future<void> write(String key, String value) async => _m[key] = value;
  @override
  Future<void> delete(String key) async => _m.remove(key);
}
