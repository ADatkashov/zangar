import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_widgets.dart' show GradientPill;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'payments_api.dart';

/// The signed-in user's payment history (server feed; statuses are the server's own words).
class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key, required this.api});

  final PaymentsApi api;

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  List<PaymentIntent>? _payments;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final payments = await widget.api.payments();
      if (!mounted) return;
      setState(() => _payments = payments);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  ZStatusKind _kind(String status) => switch (status) {
        'succeeded' => ZStatusKind.success,
        'failed' || 'cancelled' => ZStatusKind.danger,
        'processing' || 'created' => ZStatusKind.pending,
        _ => ZStatusKind.neutral,
      };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(builder: (context) {
              return Column(
                children: [
                  ZCheckoutHeader(title: s['paymentHistory'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                  Expanded(child: _body(s)),
                ],
              );
            }),
          );
        }),
      ),
    );
  }

  Widget _body(Strings s) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    if (_payments == null && !_failed) {
      return const Center(child: CircularProgressIndicator(key: Key('payments-loading')));
    }
    if (_failed && _payments == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s['orLoadFailed'], textAlign: TextAlign.center, style: zHomeText(size: u(30), color: c.ink)),
            SizedBox(height: u(24)),
            GradientPill(key: const Key('payments-retry'), label: s['retry'], compact: true, onPressed: _load),
          ],
        ),
      );
    }
    final items = _payments!;
    if (items.isEmpty) {
      return Center(child: Text(s['payHistoryEmpty'], key: const Key('payments-empty'), style: zHomeText(size: u(29), color: c.hint)));
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
      children: [
        for (final p in items) ...[
          Container(
            key: ValueKey('payment-${p.id}'),
            padding: EdgeInsets.all(u(30)),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(u(32)),
              border: Border.all(color: c.cardBorder, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(s['payForOrder'].replaceFirst('{n}', p.orderNumber), style: zHomeText(size: u(29), weight: FontWeight.w700, color: c.ink))),
                    ZStatusBadge(kind: _kind(p.status), label: s['paySt_${p.status}']),
                  ],
                ),
                SizedBox(height: u(10)),
                Text(formatPrice(p.amountTenge + p.commissionTenge), style: zHomeText(size: u(28), weight: FontWeight.w600, color: c.ink)),
                if (p.refundedTenge > 0) ...[
                  SizedBox(height: u(8)),
                  Text(s['payRefundedAmount'].replaceFirst('{amount}', formatPrice(p.refundedTenge)), style: zHomeText(size: u(26), color: c.hint)),
                ],
                SizedBox(height: u(8)),
                Text(p.createdAt.length >= 10 ? p.createdAt.substring(0, 10) : p.createdAt, style: zHomeText(size: u(24), color: c.hint)),
              ],
            ),
          ),
          SizedBox(height: u(20)),
        ],
      ],
    );
  }
}
