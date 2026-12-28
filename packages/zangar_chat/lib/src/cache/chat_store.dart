/// Encrypted key-value storage. The apps pass their Keystore/Keychain store; never plain preferences or files.
class ChatStore {
  const ChatStore({required this.read, required this.write, required this.delete});

  /// For tests and for builds without secure storage: forgotten when the app closes.
  factory ChatStore.memory([Map<String, String>? values]) {
    final map = values ?? <String, String>{};
    return ChatStore(
      read: (k) async => map[k],
      write: (k, v) async => map[k] = v,
      delete: (k) async => map.remove(k),
    );
  }

  final Future<String?> Function(String key) read;
  final Future<void> Function(String key, String value) write;
  final Future<void> Function(String key) delete;
}
