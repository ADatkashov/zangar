import '../catalog/catalog_api.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';

/// One refresh of the Control dashboard. Orders are required. Secondary
/// datasets may be unavailable to the current operator.
class AnalyticsSample {
  const AnalyticsSample({
    this.orders,
    this.payments = const [],
    this.clients = const [],
    this.partners = const [],
    this.specialists = const [],
    this.services = const [],
    this.totals = const {},
    this.categoryNames = const {},
    this.cityNames = const {},
  });

  final List<ControlOrder>? orders;
  final List<ControlPayment> payments;
  final List<ClientRow> clients;
  final List<Partner> partners;
  final List<GlobalSpecialist> specialists;
  final List<CatalogService> services;
  final Map<String, int> totals;
  final Map<String, String> categoryNames;
  final Map<String, String> cityNames;

  static Future<List<T>> _optional<T>(Future<List<T>> Function()? fetch) async {
    if (fetch == null) return const [];
    try {
      return await fetch();
    } catch (_) {
      return const [];
    }
  }

  static Future<AnalyticsSample> load(
    ControlOrdersApi api,
    String lang, {
    CatalogApi? catalog,
    PartnersApi? partners,
  }) async {
    final orders = await api.list();
    final payments = await _optional<ControlPayment>(() => api.payments());
    var categories = const <String, String>{};
    var cities = const <String, String>{};
    if (catalog != null) {
      try {
        final cats = await catalog.categories();
        categories = {for (final c in cats) c.id: c.title(lang)};
        final list = await catalog.cities(lang);
        cities = {for (final c in list) c.slug: c.name};
      } catch (_) {
        categories = const {};
        cities = const {};
      }
    }
    return AnalyticsSample(
      orders: orders,
      payments: payments,
      categoryNames: categories,
      cityNames: cities,
      totals: await readTotals(api),
      clients: await _optional<ClientRow>(catalog?.clients),
      services: await _optional<CatalogService>(catalog?.services),
      partners: await _optional<Partner>(partners?.partners),
      specialists: await _optional<GlobalSpecialist>(
        partners?.controlSpecialists,
      ),
    );
  }
}
