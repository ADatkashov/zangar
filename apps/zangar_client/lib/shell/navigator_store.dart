import 'package:zangar_identity/zangar_identity.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

/// Keeps the remembered navigator in the same [SecureStore] as the other app settings.
class SecureNavigatorStore implements NavigatorChoiceStore {
  const SecureNavigatorStore(this._store);

  final SecureStore _store;

  @override
  Future<String?> read(String key) => _store.read(key);

  @override
  Future<void> write(String key, String? value) => value == null ? _store.delete(key) : _store.write(key, value);
}
