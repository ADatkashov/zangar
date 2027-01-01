import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../finance/finance_api.dart';
import '../orders/orders_api.dart';
import '../realtime/live.dart';
import 'localization/orders_v31_loc.dart';
import 'ops/refund_dialog.dart';
import 'order_direct_payment.dart';
import 'order_v31.dart';
import 'strings.dart';

/// Payment tab (slot 048): the order's latest intent settlement from the server —
/// amounts are never computed client-side. No intent means an honest empty state.
class OrderPaymentTab extends StatefulWidget {
  const OrderPaymentTab({
    super.key,
    required this.order,
    required this.api,
    this.finance,
    this.direct,
    this.onChanged,
    this.revision = 0,
    this.refundAttempt,
  });

  /// Kept by the order card, so a retry of an unanswered refund repeats the same request.
  final RefundAttempt? refundAttempt;

  /// Grows when a live signal asks for the settlement again.
  final int revision;

  /// Resolves to the payment when it is direct; then the settlement is not read at all.
  final Future<FinancePaymentDetail?>? direct;
  final FinanceApi? finance;
  final VoidCallback? onChanged;

  final ControlOrder order;
  final ControlOrdersApi api;

  @override
  State<OrderPaymentTab> createState() => _OrderPaymentTabState();
}

class _OrderPaymentTabState extends State<OrderPaymentTab> {
  Future<OrderSettlement>? _settlement;

  @override
  void didUpdateWidget(OrderPaymentTab old) {
    super.didUpdateWidget(old);
    final intentId = widget.order.paymentIntentId;
    if (old.order.paymentIntentId != intentId) {
      _settlement = null;
    } else if (old.revision != widget.revision && _settlement != null && intentId != null) {
      silently(() => widget.api.settlement(intentId), (read) {
        if (mounted) setState(() { _settlement = SynchronousFuture(read); });
      });
    }
  }

  static String _tenge(int v) {
    final digits = v.abs().toString();
    final buf = StringBuffer(v < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
      buf.write(digits[i]);
    }
    return '$buf ₸';
  }

  @override
  Widget build(BuildContext context) => OrderV31Theme(builder: _tab);

  Widget _tab(BuildContext context) {
    final s = Strings.of(context);
    final intentId = widget.order.paymentIntentId;
    if (intentId == null) {
      return OrderTabBody31(child: ZV31State.empty(key: const Key('pay-none'), title: s['payNone']));
    }
    final direct = widget.direct;
    final finance = widget.finance;
    if (direct == null || finance == null) return _settlementView(context, s, intentId);
    return FutureBuilder<FinancePaymentDetail?>(
      future: direct,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const OrderTabBody31(child: ZSkeleton(key: Key('pay-loading'), height: 160));
        }
        final d = snapshot.data;
        if (d == null) return _settlementView(context, s, intentId);
        return OrderTabBody31(
          listKey: const Key('pay-body'),
          child: OrderDirectPaymentCards(
            detail: d,
            finance: finance,
            onChanged: widget.onChanged,
            attempt: widget.refundAttempt,
          ),
        );
      },
    );
  }

  Widget _settlementView(BuildContext context, Strings s, String intentId) {
    String kindLabel(String kind) => switch (kind) {
      'partner_payable' => s['payKindPartner'],
      'platform_commission' => s['payKindCommission'],
      'partner_clawback' => s['payKindClawback'],
      _ => kind,
    };
    return FutureBuilder<OrderSettlement>(
      future: _settlement ??= widget.api.settlement(intentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const OrderTabBody31(child: ZSkeleton(key: Key('pay-loading'), height: 160));
        }
        final st = snapshot.data;
        if (snapshot.hasError || st == null) {
          return OrderTabBody31(
            child: ZV31State.error(
              key: const Key('pay-failed'),
              title: s['dirFailed'],
              action: s['retry'],
              onAction: () => setState(() {
                _settlement = null;
              }),
            ),
          );
        }
        final tone = switch (st.status) {
          'succeeded' => ZV31Tone.success,
          'failed' || 'cancelled' => ZV31Tone.danger,
          'refunded' || 'partially_refunded' => ZV31Tone.warning,
          _ => ZV31Tone.info,
        };
        final summary = OrderCard31(
          key: const Key('pay-summary'),
          title: s['odTabPayment'],
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Text(s['payStatus'], style: ZV31Text.body.copyWith(color: ZV31.of(context).inkMuted)),
                ZV31StatusTag(paymentStatusLabel(s, st.status), tone: tone),
              ],
            ),
            OrderLine31(s['payAmount'], _tenge(st.amountTenge)),
            OrderLine31(s['payRefunded'], _tenge(st.refundedTenge)),
            OrderLine31(s['payProvider'], st.provider),
            Text(s['oaCancelNote'], style: ZV31Text.micro.copyWith(color: ZV31.of(context).inkMuted)),
          ],
        );
        final commission = OrderCard31(
          title: orderV31Text(context, 'commission'),
          children: [
            OrderLine31(s['payCommission'], _tenge(st.commissionTenge)),
            OrderLine31(s['payPartnerPayable'], _tenge(st.partnerPayableTenge)),
            OrderLine31(s['payPlatform'], _tenge(st.platformCommissionTenge)),
          ],
        );
        final Widget? entries = st.entries.isEmpty
            ? null
            : OrderCard31(
                key: const Key('pay-entries'),
                title: orderV31Text(context, 'moves'),
                children: [
                  for (final e in st.entries)
                    OrderTileRow31(
                      key: Key('pay-entry-${e.kind}-${e.amountTenge}'),
                      glyph: ZV31Glyph.list,
                      title: kindLabel(e.kind),
                      subtitle: e.createdAt == null ? null : formatWhen(s.lang, e.createdAt!),
                      trailing: _tenge(e.amountTenge),
                    ),
                ],
              );
        return OrderTabBody31(
          listKey: const Key('pay-body'),
          child: OrderColumns31(start: [summary], end: [?entries, commission]),
        );
      },
    );
  }
}
