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

/// The Home call for a visitor without a profile, whose chosen city therefore travels with the request.
abstract interface class GuestHomeApi implements HomeApi {
  /// Fails with `city_not_found` when the city is no longer served.
  Future<HomeData> homeInCity(String lang, String? city);
}

/// The reads and writes behind the Home blocks: "All" pages, masters and what the customer viewed or marked.
abstract interface class HomeBrowseApi implements GuestHomeApi {
  /// Home with a guest's own recently viewed services, which only the phone knows.
  Future<HomeData> homeWithRecent(String lang, String? city, List<String> recent);

  /// One block in full, [page] counted from 0.
  Future<HomeSectionPage> section(String key, {required String lang, String? city, int page = 0, List<String> recent = const []});

  Future<HomeMasterProfile> master(String id, {required String lang, String? city});

  Future<void> setMasterFavorite(String masterId, bool favorite);

  /// Remembers that the signed-in customer opened a service.
  Future<void> recordView(String serviceId);
}
