import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:zangar_identity/zangar_identity.dart';

/// [SecureStore] backed by flutter_secure_storage: values are encrypted by the platform (Android Keystore / iOS Keychain).
/// Never SharedPreferences or plain files. Auto-backup is disabled in the manifest so ciphertext is not restored on a new device.
class KeystoreStore implements SecureStore {
  KeystoreStore([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage(
            aOptions: AndroidOptions(),
            // Readable after the first unlock (background push) and never migrated to another device, like Android.
            iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
          );

  final FlutterSecureStorage _s;

  @override
  Future<String?> read(String key) => _s.read(key: key);

  @override
  Future<void> write(String key, String value) => _s.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _s.delete(key: key);
}
