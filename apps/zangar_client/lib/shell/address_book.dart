import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:zangar_identity/zangar_identity.dart';

/// An address the user saved for quick booking. Kept ONLY on this phone: the backend has no address endpoint yet.
@immutable
class SavedAddress {
  const SavedAddress({required this.id, required this.label, required this.street, this.apartment = ''});
  final String id;
  final String label;
  final String street;
  final String apartment;

  Map<String, Object?> toJson() => {'id': id, 'label': label, 'street': street, 'apartment': apartment};

  static SavedAddress? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], street = j['street'];
    if (id is! String || street is! String || street.trim().isEmpty) return null;
    return SavedAddress(id: id, label: j['label'] is String ? j['label'] as String : '', street: street, apartment: j['apartment'] is String ? j['apartment'] as String : '');
  }
}

/// Local address book. Cleared on sign-out so the next person on a shared phone never sees it.
class AddressBook extends ChangeNotifier {
  AddressBook({this._store});

  static const storeKey = 'zangar.addresses';
  static const maxAddresses = 10;

  final SecureStore? _store;
  List<SavedAddress> _items = const [];
  int _seq = 0;

  List<SavedAddress> get items => _items;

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

  /// Adds or replaces (same id). Returns false when the limit is reached.
  Future<bool> save({String? id, required String label, required String street, String apartment = ''}) async {
    final cleanStreet = street.trim();
    if (cleanStreet.isEmpty) return false;
    final next = [..._items];
    final entry = SavedAddress(id: id ?? '${DateTime.now().microsecondsSinceEpoch}-${_seq++}', label: label.trim(), street: cleanStreet, apartment: apartment.trim());
    final at = next.indexWhere((a) => a.id == entry.id);
    if (at >= 0) {
      next[at] = entry;
    } else {
      if (next.length >= maxAddresses) return false;
      next.add(entry);
    }
    _items = next;
    notifyListeners();
    await _persist();
    return true;
  }

  Future<void> remove(String id) async {
    _items = _items.where((a) => a.id != id).toList();
    notifyListeners();
    await _persist();
  }

  Future<void> clear() async {
    _items = const [];
    notifyListeners();
    await _store?.delete(storeKey);
  }

  Future<void> _persist() async => _store?.write(storeKey, json.encode([for (final a in _items) a.toJson()]));
}
