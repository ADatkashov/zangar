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
    this.incomplete = false,
  });

  /// A secondary dataset failed to load, so zeros and missing names may not be real.
  final bool incomplete;

  final List<ControlOrder>? orders;
  final List<ControlPayment> payments;
  final List<ClientRow> clients;
  final List<Partner> partners;
  final List<GlobalSpecialist> specialists;
  final List<CatalogService> services;
  final Map<String, int> totals;
  final Map<String, String> categoryNames;
  final Map<String, String> cityNames;

  static const _captured = {'succeeded', 'partially_refunded', 'refunded'};

  int get _listCaptured => payments.where((p) => _captured.contains(p.status)).fold(0, (a, p) => a + p.amountTenge);
  int get _listRefunded => payments.where((p) => _captured.contains(p.status)).fold(0, (a, p) => a + p.refundedTenge);

  /// The all-time totals come from the settlement ledger, so they can never be below what the loaded (partial) payment list
  /// shows. When they are, some captured payments have no ledger entries and the ledger figure would be wrong.
  bool get ledgerIncomplete {
    final ledger = totals['gmvTenge'];
    return ledger != null && _listCaptured > ledger;
  }

  /// GMV, refunds and after-refunds: the ledger's, or those of the loaded payments when the ledger is incomplete. Null when
  /// the server sent no totals.
  int? get gmvTenge => ledgerIncomplete ? _listCaptured : totals['gmvTenge'];
  int? get refundsTenge => ledgerIncomplete ? _listRefunded : totals['refundsTenge'];
  int? get retainedTenge => ledgerIncomplete ? _listCaptured - _listRefunded : totals['retainedTenge'];

  static Future<List<T>> _optional<T>(Future<List<T>> Function()? fetch, void Function() failed) async {
    if (fetch == null) return const [];
    try {
      return await fetch();
    } catch (_) {
      failed();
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
    var incomplete = false;
    void failed() => incomplete = true;
    final payments = await _optional<ControlPayment>(() => api.payments(), failed);
    var categories = const <String, String>{};
    var cities = const <String, String>{};
    if (catalog != null) {
      try {
        final cats = await catalog.categories();
        categories = {for (final c in cats) c.id: c.title(lang)};
        final list = await catalog.cities(lang);
        cities = {for (final c in list) c.slug: c.name};
      } catch (_) {
        failed();
        categories = const {};
        cities = const {};
      }
    }
    final totals = await readTotals(api);
    final clients = await _optional<ClientRow>(catalog?.clients, failed);
    final services = await _optional<CatalogService>(catalog?.services, failed);
    final companies = await _optional<Partner>(partners?.partners, failed);
    final specialists = await _optional<GlobalSpecialist>(partners?.controlSpecialists, failed);
    return AnalyticsSample(
      orders: orders,
      payments: payments,
      categoryNames: categories,
      cityNames: cities,
      totals: totals,
      clients: clients,
      services: services,
      partners: companies,
      specialists: specialists,
      incomplete: incomplete,
    );
  }
}
