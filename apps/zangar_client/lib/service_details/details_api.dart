import 'details_models.dart';

/// Server side of the service details screen (implemented by the Home Services HTTP backend).
abstract interface class ServiceDetailsApi {
  /// One localised service for [city] (a city slug; null = the user's profile city). `404 service_not_found` when it is inactive.
  Future<ServiceDetails> details(String id, {String? city, required String lang});
}
