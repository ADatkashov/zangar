import 'package:flutter/widgets.dart';

import '../checkout/scope.dart';
import 'payments_api.dart';

/// The payments side of the signed-in backend, or the honest "not connected" one.
PaymentsApi paymentsApiOf(BuildContext context) {
  final api = context.dependOnInheritedWidgetOfExactType<CheckoutScope>()?.api;
  return api is PaymentsApi ? api as PaymentsApi : const NotConnectedPaymentsApi();
}

/// The server's payment mode. Fails safe to direct: an unreadable config never shows card features.
Future<PaymentConfig> loadPaymentConfig(PaymentsApi api) async {
  try {
    return await api.paymentConfig();
  } on Object {
    return PaymentConfig.direct;
  }
}

/// Builds with [PaymentConfig.direct] until (and unless) the server says otherwise.
class PaymentConfigBuilder extends StatefulWidget {
  const PaymentConfigBuilder({super.key, required this.api, required this.builder});

  final PaymentsApi api;
  final Widget Function(BuildContext context, PaymentConfig config) builder;

  @override
  State<PaymentConfigBuilder> createState() => _PaymentConfigBuilderState();
}

class _PaymentConfigBuilderState extends State<PaymentConfigBuilder> {
  PaymentConfig _config = PaymentConfig.direct;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final config = await loadPaymentConfig(widget.api);
    if (mounted) setState(() => _config = config);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _config);
}
