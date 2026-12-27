import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../orders/orders_widgets.dart' show GradientPill;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'payment_detail_screen.dart';
import 'payment_widgets.dart';
import 'payments_api.dart';

/// The signed-in user's payment history (server feed; statuses are the server's own words).
class PaymentHistoryScreen extends StatefulWidget {
  const PaymentHistoryScreen({super.key, required this.api, this.payScreen});

  final PaymentsApi api;

  /// Passed on to [PaymentDetailScreen.payScreen].
  final Widget Function(PaymentIntent payment)? payScreen;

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
    return RealtimeRefresh(topics: const {RealtimeTopics.payment}, onRefresh: _load, child: Scaffold(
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
    ));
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
            Text(s['payLoadFailed'], textAlign: TextAlign.center, style: zHomeText(size: u(30), color: c.ink)),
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
          Semantics(
            button: true,
            child: InkWell(
              key: ValueKey('payment-${p.id}'),
              borderRadius: BorderRadius.circular(u(32)),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PaymentDetailScreen(api: widget.api, intentId: p.id, payScreen: widget.payScreen)));
                if (mounted) await _load();
              },
              child: PaymentCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: u(16),
                      runSpacing: u(10),
                      children: [
                        PaymentText(s['payForOrder'].replaceFirst('{n}', p.orderNumber), weight: FontWeight.w700),
                        ZStatusBadge(kind: _kind(p.status), label: paymentStatusLabel(s, p)),
                      ],
                    ),
                    SizedBox(height: u(10)),
                    PaymentText(formatPrice(p.amountTenge), size: 28, weight: FontWeight.w600),
                    if (p.method != null) PaymentText(paymentMethodLabel(s, p.method!), size: 26, hint: true),
                    if (paymentRefundedLine(s, p) != null) PaymentText(paymentRefundedLine(s, p)!, size: 26, hint: true),
                    if (p.openReturns > 0) PaymentText(s['dpOpenReturn'], size: 26, weight: FontWeight.w700),
                    PaymentText(p.createdAt.length >= 10 ? p.createdAt.substring(0, 10) : p.createdAt, size: 24, hint: true),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(height: u(20)),
        ],
      ],
    );
  }
}
