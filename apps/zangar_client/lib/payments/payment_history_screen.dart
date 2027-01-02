import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../account/account_widgets.dart';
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

  IconData _icon(String status) => switch (status) {
        'succeeded' => Icons.check_circle_outline_rounded,
        'failed' || 'cancelled' => Icons.error_outline_rounded,
        'processing' || 'created' => Icons.schedule_rounded,
        _ => Icons.receipt_long_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RealtimeRefresh(
      topics: const {RealtimeTopics.payment},
      onRefresh: _load,
      child: AccountTheme(
        builder: (_) => Scaffold(
          body: Column(children: [
            AccountHeader(title: s['paymentHistory'], backLabel: s['detailsBack']),
            Expanded(child: AccountTheme(builder: (context) => _body(context, s))),
          ]),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    if (_payments == null && !_failed) {
      return const Center(child: CircularProgressIndicator(key: Key('payments-loading')));
    }
    if (_failed && _payments == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(s['payLoadFailed'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.ink)),
            const SizedBox(height: 16),
            FilledButton(key: const Key('payments-retry'), onPressed: _load, child: Text(s['retry'])),
          ]),
        ),
      );
    }
    final items = _payments!;
    if (items.isEmpty) {
      return Center(child: Text(s['payHistoryEmpty'], key: const Key('payments-empty'), style: ZV31Text.body.copyWith(color: z.inkMuted)));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [AccountCard(children: [for (final p in items) _row(context, s, p)])],
    );
  }

  Widget _row(BuildContext context, Strings s, PaymentIntent p) {
    final z = ZV31.of(context);
    final detail = ZV31Text.caption.copyWith(color: z.inkMuted);
    return MergeSemantics(
      child: InkWell(
        key: ValueKey('payment-${p.id}'),
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PaymentDetailScreen(api: widget.api, intentId: p.id, payScreen: widget.payScreen)));
          if (mounted) await _load();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(children: [
            AccountGlyph(icon: _icon(p.status), color: z.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // The amount moves under the title when both do not fit (narrow screen, large text).
                // Full width, so the amount stands in its own column on the right (127:104585).
                SizedBox(width: double.infinity, child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                    Text(s['payForOrder'].replaceFirst('{n}', p.orderNumber), style: ZV31Text.subtitle.copyWith(color: z.ink)),
                    Text(formatPrice(p.amountTenge), style: ZV31Text.label.copyWith(color: z.ink)),
                  ])),
                Wrap(children: [Text('${paymentWhen(s, p.createdAt)} · ', style: detail), Text(paymentStatusLabel(s, p), style: detail)]),
                if (p.method != null) Text(paymentMethodLabel(s, p.method!), style: detail),
                if (paymentRefundedLine(s, p) != null) Text(paymentRefundedLine(s, p)!, style: detail),
                if (p.openReturns > 0) Text(s['dpOpenReturn'], style: ZV31Text.captionStrong.copyWith(color: z.ink)),
              ]),
            ),
            const SizedBox(width: 8),
            ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
          ]),
        ),
      ),
    );
  }
}
