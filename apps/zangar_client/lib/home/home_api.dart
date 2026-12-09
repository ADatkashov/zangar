import '../booking/models.dart';
import 'home_models.dart';

/// Server side of the Home screen (implemented by the Home Services HTTP backend).
abstract interface class HomeApi {
  /// Everything the Home screen shows in one call, localised (`ru`, `kk` or `en`).
  Future<HomeData> home(String lang);

  /// Idempotent on the server: marking a favourite twice or removing a non-favourite is not an error.
  Future<void> setFavorite(String serviceId, bool favorite);

  /// One catalog service, to open it from a popular card or a banner.
  Future<ServiceOffer> service(String id);
}
