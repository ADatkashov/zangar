import 'package:flutter/foundation.dart' show SynchronousFuture;

import '../catalog/catalog_api.dart';
import '../disputes/disputes_api.dart';
import '../disputes/models.dart' show ControlApiException, Dispute;
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../support/support_api.dart';
import '../net/server_caps.dart';

/// One refresh owns one set of requests, including any legacy fallback reads.
class OverviewData {
  OverviewData({
    required this.disputesApi,
    required this.supportApi,
    required this.ordersApi,
    required this.partnersApi,
    required this.catalogApi,
  }) {
    disputeList = _fetch(disputesApi.list);
    supportList = _fetch(() => supportApi.list(status: 'open'));
    _countQueues();
    orders = _fetch(ordersApi?.list);
    summary = _loadSummary();
    clients = summary.then<String?>((value) async {
      if (value != null) return value.clients.toString();
      return _clientTotal();
    }, onError: (Object _) => null);
    partners = summary.then<String?>((value) async {
      if (value != null) return value.partners.toString();
      final count = await _count(partnersApi?.partners);
      return count == null
          ? null
          : count >= ServerCaps.partners
          ? '≥$count'
          : '$count';
    }, onError: (Object _) => null);
  }

  OverviewData._(
    this.disputesApi,
    this.supportApi,
    this.ordersApi,
    this.partnersApi,
    this.catalogApi,
  );

  /// The same reads, already completed, so a background refresh swaps in without skeletons. A figure that could not
  /// be read keeps its value from [previous]; a refused or failed snapshot keeps everything (returns null).
  Future<OverviewData?> settledOver(OverviewData previous) async {
    try {
      final next = OverviewData._(disputesApi, supportApi, ordersApi, partnersApi, catalogApi);
      next.summary = SynchronousFuture(await summary ?? await previous.summary);
      next.disputeList = SynchronousFuture(await disputeList ?? await previous.disputeList);
      next.supportList = SynchronousFuture(await supportList ?? await previous.supportList);
      next._countQueues();
      next.orders = SynchronousFuture(await orders ?? await previous.orders);
      next.clients = SynchronousFuture(await clients ?? await previous.clients);
      next.partners = SynchronousFuture(await partners ?? await previous.partners);
      return next;
    } on Object {
      return null;
    }
  }

  final DisputesApi disputesApi;
  final SupportApi supportApi;
  final ControlOrdersApi? ordersApi;
  final PartnersApi? partnersApi;
  final CatalogApi? catalogApi;

  /// Every dispute and the open support requests; the counts below are read from them.
  late final Future<List<Dispute>?> disputeList;
  late final Future<List<SupportRequest>?> supportList;
  late final Future<int?> disputes;
  late final Future<int?> support;
  late final Future<List<ControlOrder>?> orders;
  late final Future<String?> clients;
  late final Future<String?> partners;
  late final Future<DashboardSummary?> summary;

  void _countQueues() {
    disputes = disputeList.then((all) => all?.where((d) => d.isOpen).length);
    support = supportList.then((all) => all?.length);
  }

  Future<DashboardSummary?> _loadSummary() async {
    final api = ordersApi;
    if (api is! DashboardApi) return null;
    try {
      return await (api as DashboardApi).dashboard();
    } on ControlApiException catch (e) {
      if (e.forbidden || e.status == 401) rethrow;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _clientTotal() async {
    final api = catalogApi;
    if (api == null) return null;
    if (api is ClientPageApi) {
      try {
        final page = await (api as ClientPageApi).clientPage(
          query: '',
          activity: 'all',
          sort: 'last',
          limit: 1,
          offset: 0,
        );
        return page.total.toString();
      } on ControlApiException catch (e) {
        if (!e.notFound) return null;
      } catch (_) {
        return null;
      }
    }
    final total = await _count(api.clients);
    return total == null
        ? null
        : total >= ServerCaps.clients
        ? '≥$total'
        : '$total';
  }

  Future<int?> _count<T>(Future<List<T>> Function()? fetch) async {
    if (fetch == null) return null;
    try {
      return (await fetch()).length;
    } catch (_) {
      return null;
    }
  }

  Future<List<T>?> _fetch<T>(Future<List<T>> Function()? fetch) async {
    if (fetch == null) return null;
    try {
      return await fetch();
    } catch (_) {
      return null;
    }
  }
}
