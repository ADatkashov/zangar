import '../orders/orders_api.dart';
import 'payments_api.dart';

final _clients = Expando<PaymentsApi>();

/// The payments client of a host: the real orders API shares its session; test doubles provide their own.
PaymentsApi? paymentsOf(Object api) => switch (api) {
  PaymentsProvider p => p.payments,
  HttpOrdersApi h => _clients[h] ??= HttpPaymentsApi(baseUrl: h.baseUrl, send: h.send, timeout: h.timeout),
  _ => null,
};
