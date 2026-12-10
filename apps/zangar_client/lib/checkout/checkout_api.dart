import 'dart:typed_data';

/// A reserved photo: the server id and the short-lived URL the bytes are PUT to. The URL is a credential: never log or persist it.
class PhotoTicket {
  const PhotoTicket({required this.id, required this.uploadUrl});
  final String id;
  final String uploadUrl;
}

/// An address found by search or reverse lookup.
class GeoPlace {
  const GeoPlace({required this.label, required this.street, required this.latitude, required this.longitude});
  final String label;
  final String street;
  final double latitude;
  final double longitude;
}

/// Start point and bounds of a city (from the server).
class GeoCity {
  const GeoCity({required this.slug, required this.centerLatitude, required this.centerLongitude, required this.south, required this.west, required this.north, required this.east});
  final String slug;
  final double centerLatitude;
  final double centerLongitude;
  final double south;
  final double west;
  final double north;
  final double east;

  bool contains(double lat, double lon) => lat >= south && lat <= north && lon >= west && lon <= east;
}

/// The server side of the checkout besides the order itself (implemented by the Home Services HTTP backend).
abstract interface class CheckoutApi {
  /// Reserves a photo of the problem. `409 photo_limit` throws a `BookingApiException`.
  Future<PhotoTicket> reservePhoto(String contentType, int sizeBytes);

  /// Tells the server to verify the object and mark the photo uploaded.
  Future<void> confirmPhoto(String id);

  /// Removes an unattached photo (idempotent).
  Future<void> deletePhoto(String id);

  /// A fresh short-lived read URL of an own uploaded photo (restoring a draft).
  Future<String> photoUrl(String id);

  Future<GeoCity> cityBounds(String city);

  Future<List<GeoPlace>> searchAddress(String query, {required String city, required String lang});

  /// Null when nothing is known at the point. Throws for a point outside the city or when the geocoder is unavailable.
  Future<GeoPlace?> reverse(double latitude, double longitude, {required String city, required String lang});

  /// The unfinished checkout of this service, or null.
  Future<Map<String, Object?>?> loadDraft(String serviceId);
  Future<void> saveDraft(String serviceId, Map<String, Object?> draft);
  Future<void> deleteDraft(String serviceId);
}

/// Sends bytes to a presigned URL (HTTP PUT, no Authorization header). [onProgress] gets 0..1.
abstract interface class PhotoUploader {
  Future<void> put(String url, Uint8List bytes, String contentType, void Function(double) onProgress);
}
