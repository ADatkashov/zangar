import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:zangar_identity/zangar_identity.dart';

import '../addresses/address_api.dart';

export '../addresses/address_api.dart';

enum AddressSave { saved, invalid, limit, failed }

/// The user's addresses. They live on the server, so they follow the account to every device; the phone keeps only a cache
/// (shown instantly and offline) that is wiped on sign-out so the next person on a shared phone never sees it.
class AddressBook extends ChangeNotifier {
  AddressBook({this._store, this._remote});

  static const storeKey = 'zangar.addresses';
  static const maxAddresses = 10;
  static final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');

  final SecureStore? _store;
  final AddressApi? _remote;
  List<SavedAddress> _items = const [];
  bool _syncing = false;
  bool _syncFailed = false;
  /// Grows on every sign-out: an answer requested before it belongs to the previous account and is dropped.
  int _session = 0;

  List<SavedAddress> get items => _items;
  bool get syncing => _syncing;

  /// True when the last attempt to reach the server failed: the list shown is the cached one.
  bool get syncFailed => _syncFailed;

  static String newId() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String h(int from, int to) => b.sublist(from, to).map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h(0, 4)}-${h(4, 6)}-${h(6, 8)}-${h(8, 10)}-${h(10, 16)}';
  }

  Future<void> load() async {
    final s = _store;
    if (s == null) return;
    try {
      final raw = await s.read(storeKey);
      if (raw == null) return;
      final list = json.decode(raw);
      if (list is List) {
        _items = [for (final e in list) ?SavedAddress.fromJson(e)];
        notifyListeners();
      }
    } on Object {
      // Unreadable data is ignored; the list starts empty.
    }
  }

  /// Fetches the account's addresses from the server and replaces the cache. Addresses saved on this phone by an older version
  /// (no server copy, id is not a UUID) are uploaded once, then the server list wins.
  Future<void> sync() async {
    final remote = _remote;
    if (remote == null || _syncing) return;
    final session = _session;
    _syncing = true;
    notifyListeners();
    try {
      for (final legacy in _items.where((a) => !_uuid.hasMatch(a.id)).toList()) {
        if (session != _session) return;
        try {
          await remote.putAddress(SavedAddress(id: newId(), label: legacy.label, street: legacy.street, apartment: legacy.apartment));
        } on Object {
          // over the limit or offline: the server list below stays the truth; the legacy entry is dropped only after a successful fetch
        }
      }
      if (session != _session) return;
      final list = await remote.listAddresses();
      if (session != _session) return;
      _items = list;
      _syncFailed = false;
      await _persist();
    } on Object {
      if (session == _session) _syncFailed = true;
    } finally {
      if (session == _session) {
        _syncing = false;
        notifyListeners();
      }
    }
  }

  /// Adds or replaces (same id) on the server first; the list changes only after the server accepted it.
  Future<AddressSave> save({String? id, required String label, required String street, String apartment = '', double? latitude, double? longitude, String entrance = '', String floor = '', String comment = ''}) async {
    final cleanStreet = street.trim();
    if (cleanStreet.isEmpty) return AddressSave.invalid;
    final point = latitude != null && longitude != null;
    final entry = SavedAddress(
      id: id ?? newId(),
      label: label.trim(),
      street: cleanStreet,
      apartment: apartment.trim(),
      latitude: point ? latitude : null,
      longitude: point ? longitude : null,
      entrance: entrance.trim(),
      floor: floor.trim(),
      comment: comment.trim(),
    );
    final at = _items.indexWhere((a) => a.id == entry.id);
    if (at < 0 && _items.length >= maxAddresses) return AddressSave.limit;
    final remote = _remote;
    final session = _session;
    if (remote != null) {
      try {
        await remote.putAddress(entry);
      } on AddressLimitReached {
        return AddressSave.limit;
      } on Object {
        return AddressSave.failed;
      }
    }
    if (session != _session) return AddressSave.saved;
    final next = [..._items];
    if (at >= 0) {
      next[at] = entry;
    } else {
      next.add(entry);
    }
    _items = next;
    notifyListeners();
    await _persist();
    return AddressSave.saved;
  }

  /// Returns false (and keeps the address) when the server could not be reached.
  Future<bool> remove(String id) async {
    final remote = _remote;
    final session = _session;
    if (remote != null && _uuid.hasMatch(id)) {
      try {
        await remote.deleteAddress(id);
      } on Object {
        return false;
      }
    }
    if (session != _session) return true;
    _items = _items.where((a) => a.id != id).toList();
    notifyListeners();
    await _persist();
    return true;
  }

  /// Wipes only this phone's cache (sign-out). The addresses stay on the account.
  Future<void> clear() async {
    _session++;
    _syncing = false;
    _items = const [];
    _syncFailed = false;
    notifyListeners();
    await _store?.delete(storeKey);
  }

  Future<void> _persist() async => _store?.write(storeKey, json.encode([for (final a in _items) a.toJson()]));
}
