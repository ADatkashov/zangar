import 'package:flutter/foundation.dart' show immutable;

/// An address the user saved for quick booking. The server (`/api/v1/me/addresses`) is the source of truth; this phone keeps a cache.
@immutable
class SavedAddress {
  const SavedAddress({
    required this.id,
    required this.label,
    required this.street,
    this.apartment = '',
    this.latitude,
    this.longitude,
    this.entrance = '',
    this.floor = '',
    this.comment = '',
  });
  final String id;
  final String label;
  final String street;
  final String apartment;

  /// The point on the map (both or neither) and the entrance details, when the address was chosen on the map.
  final double? latitude;
  final double? longitude;
  final String entrance;
  final String floor;
  final String comment;

  Map<String, Object?> toJson() => {'id': id, ...toWriteJson()};

  /// The address ID belongs in the PUT URL and in the cache, never in the request body.
  Map<String, Object?> toWriteJson() => {
    'label': label,
    'street': street,
    'apartment': apartment,
    if (latitude != null && longitude != null) ...{'latitude': latitude, 'longitude': longitude},
    if (entrance.isNotEmpty) 'entrance': entrance,
    if (floor.isNotEmpty) 'floor': floor,
    if (comment.isNotEmpty) 'comment': comment,
  };

  static SavedAddress? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], street = j['street'];
    if (id is! String || street is! String || street.trim().isEmpty) return null;
    String text(String k) => j[k] is String ? j[k] as String : '';
    final lat = j['latitude'], lon = j['longitude'];
    final point = lat is num && lon is num;
    return SavedAddress(
      id: id,
      label: text('label'),
      street: street,
      apartment: text('apartment'),
      latitude: point ? lat.toDouble() : null,
      longitude: point ? lon.toDouble() : null,
      entrance: text('entrance'),
      floor: text('floor'),
      comment: text('comment'),
    );
  }
}

/// Server side of the address book (implemented by the Home Services HTTP backend).
abstract interface class AddressApi {
  Future<List<SavedAddress>> listAddresses();

  /// Create or replace by client-generated UUID (idempotent). Throws on any failure; `422 address_limit` is [AddressLimitReached].
  Future<void> putAddress(SavedAddress a);
  Future<void> deleteAddress(String id);
}

class AddressLimitReached implements Exception {
  const AddressLimitReached();
}
