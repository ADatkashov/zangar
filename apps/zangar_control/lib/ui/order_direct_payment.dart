import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../finance/finance_api.dart';
import 'amount_format.dart';
import 'finance_display.dart';
import 'localization/loc.dart';
import 'ops/ops_parts.dart';
import 'ops/payment_card.dart';
import 'strings.dart';

/// Order payment tab for a direct payment (ADR 019): method, who confirmed receipt and the history. No settlement,
/// commission or partner accrual: nothing passed through ZANGAR.
class OrderDirectPaymentCards extends StatelessWidget {
  const OrderDirectPaymentCards({super.key, required this.detail, required this.finance, this.onChanged});
  final FinancePaymentDetail detail;
  final FinanceApi finance;

  /// The payment card was opened and may have changed something.
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final p = detail.payment;
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: ZangarColors.of(context).muted);
    return Column(
      key: const Key('pay-direct'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OpsCard(
          title: l['pay.mode.direct'],
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ZStatusBadge(
                kind: paymentStatusKind(p.status),
                label: directAwareStatus(l, p.status, mode: p.mode, confirmedByRole: p.confirmedByRole),
              ),
            ),
            const SizedBox(height: ZSpace.sm),
            opsFact(context, s['payAmount'], formatTenge(p.amountTenge)),
            opsFact(context, l['pay.method'], p.method == null ? '—' : methodLabel(l, p.method!)),
            opsFact(context, l['pay.commission'], l['pay.commissionZero']),
            opsFact(
              context,
              l['pay.confirmation'],
              p.confirmedByRole == null
                  ? l['pay.notConfirmed']
                  : [
                      l['pay.confirmedBy.${p.confirmedByRole}'],
                      if (p.confirmedAt != null) formatWhen(s.lang, p.confirmedAt!.toLocal()),
                    ].join(', '),
            ),
            opsFact(context, s['payRefunded'], formatTenge(p.refundedTenge)),
            if (p.openReturns > 0) opsFact(context, l['pay.openReturns'], '${p.openReturns}'),
            Text('${l['pay.notice']} ${l['pay.receipt']}', style: muted),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        OpsCard(
          title: l['pay.history'],
          children: [
            for (final e in detail.timeline)
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.xs),
                child: Text(
                  [
                    directEventLabel(l, e.type),
                    if (e.actorRole != null) roleLabel(l, e.actorRole!),
                    if (e.amountTenge != null) formatTenge(e.amountTenge),
                    formatWhen(s.lang, e.createdAt.toLocal()),
                    if ((e.reason ?? '').isNotEmpty) e.reason!,
                  ].join(' · '),
                ),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                key: const Key('pay-open-card'),
                onPressed: () async {
                  await Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(builder: (_) => PaymentCardScreen(api: finance, intentId: p.intentId)),
                  );
                  onChanged?.call();
                },
                child: Text(s['finDetails']),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
