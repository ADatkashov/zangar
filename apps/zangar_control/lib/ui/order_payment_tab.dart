import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../finance/finance_api.dart';
import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import '../realtime/live.dart';
import 'order_direct_payment.dart';
import 'order_info_card.dart';
import 'order_parts.dart';
import 'strings.dart';

/// Payment tab (slot 048): the order's latest intent settlement from the server —
/// amounts are never computed client-side. No intent means an honest empty state.
class OrderPaymentTab extends StatefulWidget {
  const OrderPaymentTab({
    super.key,
    required this.order,
    required this.api,
    this.extras,
    this.finance,
    this.direct,
    this.onChanged,
    this.revision = 0,
  });

  /// Grows when a live signal asks for the settlement again.
  final int revision;

  /// Resolves to the payment when it is direct; then the settlement is not read at all.
  final Future<FinancePaymentDetail?>? direct;
  final FinanceApi? finance;
  final VoidCallback? onChanged;

  final OrderExtras? extras;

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
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = widget.order;
    final intentId = o.paymentIntentId;
    if (intentId == null) {
      return ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          ZEmptyState(key: const Key('pay-none'), title: s['payNone']),
        ],
      );
    }
    final direct = widget.direct;
    final finance = widget.finance;
    if (direct == null || finance == null) return _settlementView(context, s, o, intentId);
    return FutureBuilder<FinancePaymentDetail?>(
      future: direct,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: const [ZSkeleton(key: Key('pay-loading'), height: 160)],
          );
        }
        final d = snapshot.data;
        if (d == null) return _settlementView(context, s, o, intentId);
        return ListView(
          key: const Key('pay-body'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            LayoutBuilder(
              builder: (context, bounds) {
                final info = OrderInfoCard(order: o, extras: widget.extras);
                final cards = OrderDirectPaymentCards(detail: d, finance: finance, onChanged: widget.onChanged);
                if (bounds.maxWidth < 900) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [info, const SizedBox(height: ZSpace.md), cards],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 7, child: info),
                    const SizedBox(width: ZSpace.md),
                    Expanded(flex: 5, child: cards),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _settlementView(BuildContext context, Strings s, ControlOrder o, String intentId) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
          ),
          Flexible(
            child: Text(
              value,
              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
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
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: const [ZSkeleton(key: Key('pay-loading'), height: 160)],
          );
        }
        final st = snapshot.data;
        if (snapshot.hasError || st == null) {
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              ZStateView(
                key: const Key('pay-failed'),
                icon: Icons.cloud_off_outlined,
                title: s['dirFailed'],
                actionLabel: s['retry'],
                onAction: () => setState(() { _settlement = null; }),
              ),
            ],
          );
        }
        final statusKind = switch (st.status) {
          'succeeded' => ZStatusKind.success,
          'failed' || 'cancelled' => ZStatusKind.declined,
          'refunded' || 'partially_refunded' => ZStatusKind.pending,
          _ => ZStatusKind.confirmed,
        };
        final summary = ZCard(
              key: const Key('pay-summary'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OrderSectionTitle(Icons.payments_outlined, s['odTabPayment']),
                  const SizedBox(height: ZSpace.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s['payStatus'],
                          style: t.bodyMedium?.copyWith(color: z.muted),
                        ),
                      ),
                      Flexible(
                        child: ZStatusBadge(
                          kind: statusKind,
                          label: paymentStatusLabel(s, st.status),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: ZSpace.xs),
                  fact(s['payAmount'], _tenge(st.amountTenge)),
                  fact(s['payCommission'], _tenge(st.commissionTenge)),
                  fact(s['payRefunded'], _tenge(st.refundedTenge)),
                  const Divider(height: 16),
                  fact(s['payPartnerPayable'], _tenge(st.partnerPayableTenge)),
                  fact(s['payPlatform'], _tenge(st.platformCommissionTenge)),
                  fact(s['payProvider'], st.provider),
                ],
              ),
            );
        final Widget? entries = st.entries.isEmpty
            ? null
            : ZCard(
                key: const Key('pay-entries'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OrderSectionTitle(
                      Icons.receipt_long_outlined,
                      s['payEntries'],
                    ),
                    const SizedBox(height: ZSpace.sm),
                    for (final e in st.entries)
                      Padding(
                        key: Key('pay-entry-${e.kind}-${e.amountTenge}'),
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                e.createdAt == null
                                    ? kindLabel(e.kind)
                                    : '${kindLabel(e.kind)} · ${formatWhen(s.lang, e.createdAt!)}',
                                style: t.bodyMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Flexible(
                              child: Text(
                                _tenge(e.amountTenge),
                                style: t.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                                textAlign: TextAlign.end,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
        final info = OrderInfoCard(order: o, extras: widget.extras);
        const gap = SizedBox(height: ZSpace.md);
        return ListView(
          key: const Key('pay-body'),
          padding: const EdgeInsets.all(ZSpace.md),
          children: [
            LayoutBuilder(
              builder: (context, bounds) {
                // Ref-101 composition: the order and its movements on the left, the money summary on the right.
                if (bounds.maxWidth < 900) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [info, gap, summary, if (entries != null) ...[gap, entries]],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 7, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [info, if (entries != null) ...[gap, entries]])),
                    const SizedBox(width: ZSpace.md),
                    Expanded(flex: 4, child: summary),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}
