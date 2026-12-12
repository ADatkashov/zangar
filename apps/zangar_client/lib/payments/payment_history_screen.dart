import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import '../ui/theme.dart';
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
    return Scaffold(
      appBar: AppBar(title: Text(s['paymentHistory'])),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_payments == null && !_failed) {
      return const Center(child: CircularProgressIndicator(key: Key('payments-loading')));
    }
    if (_failed && _payments == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s['orLoadFailed'], textAlign: TextAlign.center),
            const SizedBox(height: ZSpace.md),
            FilledButton(key: const Key('payments-retry'), onPressed: _load, child: Text(s['retry'])),
          ],
        ),
      );
    }
    final items = _payments!;
    if (items.isEmpty) {
      return Center(child: Text(s['payHistoryEmpty'], key: const Key('payments-empty')));
    }
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        for (final p in items) ...[
          ZCard(
            key: ValueKey('payment-${p.id}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(s['payForOrder'].replaceFirst('{n}', p.orderNumber), style: Theme.of(context).textTheme.titleMedium)),
                    ZStatusBadge(kind: _kind(p.status), label: s['paySt_${p.status}']),
                  ],
                ),
                const SizedBox(height: ZSpace.xs),
                Text(formatPrice(p.amountTenge + p.commissionTenge)),
                if (p.refundedTenge > 0) ...[
                  const SizedBox(height: ZSpace.xs),
                  Text(s['payRefundedAmount'].replaceFirst('{amount}', formatPrice(p.refundedTenge))),
                ],
                const SizedBox(height: ZSpace.xs),
                Text(p.createdAt.length >= 10 ? p.createdAt.substring(0, 10) : p.createdAt,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.sm),
        ],
      ],
    );
  }
}
