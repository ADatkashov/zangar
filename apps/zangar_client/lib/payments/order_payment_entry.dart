import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/scope.dart' show BookingScope;
import '../checkout/checkout_common.dart' show whenLabel;
import '../orders/orders_models.dart' show OrderCardData;
import '../ui/strings.dart';
import 'payment_screen.dart';
import 'payments_api.dart';

/// Payment as seen from the order history: the button's words and the screen it opens.
PaymentsApi orderPaymentsApi(Object api) => api is PaymentsApi ? api : const NotConnectedPaymentsApi();

/// The latest payment of an order, or null when there is none or it cannot be read.
Future<PaymentIntent?> loadOrderPayment(PaymentsApi api, String orderId) async {
  try {
    return await api.orderPayment(orderId);
  } on Object {
    return null;
  }
}

String orderPaymentButtonLabel(Strings s, PaymentIntent? p) {
  if (p == null) return s['orHPay'];
  if (p.openReturns > 0) return s['dpCheckReturn'];
  if (p.paid) return s['dpOrderPaid'];
  if (p.status == 'processing') return s[p.direct ? 'dpOrderAwaiting' : 'orHPay'];
  return s['orHPay'];
}

Future<void> openOrderPayment(BuildContext context, PaymentsApi api, OrderCardData card) async {
  final s = Strings.of(context);
  final now = CityTime.fromInstant(BookingScope.of(context).now());
  final minutes = card.slotEnd?.difference(card.slot).inMinutes ?? 60;
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => PaymentScreen(
      api: api,
      orderId: card.id,
      orderNumber: card.orderNumber,
      amountTenge: card.finalPrice ?? 0,
      serviceTitle: card.serviceTitle,
      serviceCategory: card.category,
      slotLabel: whenLabel(s, card.slot, minutes, DateTime(now.year, now.month, now.day)),
      streetLabel: [card.street, if (card.apartment.trim().isNotEmpty) '${s['apartment']} ${card.apartment.trim()}'].join(', '),
      imageUrl: card.imageUrl,
    ),
  ));
}

/// The payment screen of an unfinished payment opened from the history reached through the profile.
Widget paymentScreenFor(PaymentsApi api, PaymentIntent p) =>
    PaymentScreen(api: api, orderId: p.orderId, orderNumber: p.orderNumber, amountTenge: p.amountTenge);
