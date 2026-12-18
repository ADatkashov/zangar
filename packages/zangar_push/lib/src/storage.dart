import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small key-value seam so the installation id survives restarts and tests can run without a keystore.
abstract interface class PushStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class SecurePushStorage implements PushStorage {
  const SecurePushStorage([this._s = const FlutterSecureStorage()]);
  final FlutterSecureStorage _s;
  @override
  Future<String?> read(String key) => _s.read(key: key);
  @override
  Future<void> write(String key, String value) => _s.write(key: key, value: value);
}

class MemoryPushStorage implements PushStorage {
  final Map<String, String> values = {};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

/// Random RFC 4122 v4 id, generated once per installation. It identifies the install, not the person.
String newInstallationId([Random? random]) {
  final r = random ?? Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int from, int to) => b.sublist(from, to).map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h(0, 4)}-${h(4, 6)}-${h(6, 8)}-${h(8, 10)}-${h(10, 16)}';
}
