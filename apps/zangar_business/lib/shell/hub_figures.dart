import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../payments/orders_payments.dart';
import '../services/services_api.dart';

/// The hub's live figures. Each one is read on its own: a refused or failed read leaves its place empty.
class HubFigures {
  const HubFigures({this.awaiting, this.received, this.openDisputes, this.activeServices, this.unread = false});

  /// Payments the company has to check; null when unknown or the role has no payments.
  final int? awaiting;

  /// Received by direct payment since the first day of this month.
  final int? received;
  final int? openDisputes;
  final int? activeServices;
  final bool unread;

  static Future<T?> _best<T>(Future<T> Function() read) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  static String _day(DateTime d) => d.toIso8601String().substring(0, 10);

  static Future<HubFigures> load(OrdersApi api, {required bool payments, required DateTime now, ServicesApi? services}) async {
    final offers = services == null ? null : _best(services.list);
    final disputes = _best(() => api.partnerDisputes(status: DisputeStatus.open.name));
    final feed = _best(api.notifications);
    final money = payments ? paymentsOf(api) : null;
    int? awaiting, received;
    if (money != null) {
      final settings = await _best(money.paymentSettings);
      if (settings != null && settings.mode != 'online') {
        final all = _best(() => money.payments(limit: 1));
        final month = _best(() => money.payments(from: _day(DateTime(now.year, now.month)), to: _day(now), limit: 1));
        awaiting = (await all)?.awaitingConfirmation;
        received = (await month)?.receivedTenge;
      }
    }
    return HubFigures(awaiting: awaiting, received: received, openDisputes: (await disputes)?.length,
        activeServices: (await offers)?.where((o) => o.listedAsActive).length, unread: ((await feed)?.unread ?? 0) > 0);
  }
}
