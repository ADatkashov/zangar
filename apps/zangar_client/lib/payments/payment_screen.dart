import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'direct_payment_screen.dart';
import 'online_payment_screen.dart';
import 'payment_config.dart';
import 'payments_api.dart';

/// Payment of one order. The server decides how: `direct` (the client pays the business partner and
/// the business confirms) or `online` (a payment provider). An unreadable config means direct.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.api,
    required this.orderId,
    required this.orderNumber,
    required this.amountTenge,
    this.serviceTitle,
    this.serviceCategory,
    this.slotLabel,
    this.streetLabel,
    this.imageUrl,
  });

  final PaymentsApi api;
  final String orderId;
  final String orderNumber;
  final int amountTenge;
  final String? serviceTitle;
  final String? serviceCategory;
  final String? slotLabel;
  final String? streetLabel;
  final String? imageUrl;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  bool? _online;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  Future<void> _resolve() async {
    final config = await loadPaymentConfig(widget.api);
    PaymentIntent? payment;
    try {
      payment = await widget.api.orderPayment(widget.orderId);
    } on Object {
      // The chosen screen loads it again and shows the failure with a retry.
    }
    if (mounted) setState(() => _online = _isOnline(config, payment));
  }

  /// A payment keeps its own mode: money that is moving or has moved is shown the way it was made.
  /// Anything still to be paid follows the server's current mode, except an unfinished direct payment.
  static bool _isOnline(PaymentConfig config, PaymentIntent? p) {
    if (p == null || p.status == 'failed' || p.status == 'cancelled') return config.online;
    if (p.direct) return false;
    return p.paid || p.status == 'processing' || config.online;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return switch (_online) {
      null => Scaffold(backgroundColor: ZHomeColors.of(context).page, body: const Center(child: CircularProgressIndicator(key: Key('pay-loading')))),
      true => OnlinePaymentScreen(
          api: w.api,
          orderId: w.orderId,
          orderNumber: w.orderNumber,
          amountTenge: w.amountTenge,
          serviceTitle: w.serviceTitle,
          serviceCategory: w.serviceCategory,
          slotLabel: w.slotLabel,
          streetLabel: w.streetLabel,
          imageUrl: w.imageUrl,
        ),
      false => DirectPaymentScreen(
          api: w.api,
          orderId: w.orderId,
          orderNumber: w.orderNumber,
          amountTenge: w.amountTenge,
          serviceTitle: w.serviceTitle,
          serviceCategory: w.serviceCategory,
          slotLabel: w.slotLabel,
          streetLabel: w.streetLabel,
          imageUrl: w.imageUrl,
        ),
    };
  }
}
