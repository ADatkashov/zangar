import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../admin/access_scope.dart';
import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_display.dart';
import '../localization/loc.dart';
import '../people_v31.dart';
import '../strings.dart';

/// The cards of the payment screen (V3.1 127:252950). The contract has no client identity, payment-system id or receipt.
class PaymentTransactionCard extends StatelessWidget {
  const PaymentTransactionCard({super.key, required this.detail});
  final FinancePaymentDetail detail;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final p = detail.payment;
    final direct = p.mode == 'direct';
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: [
              Text(l['op.txn'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
              ZStatusBadge(
                kind: paymentStatusKind(p.status),
                label: directAwareStatus(l, p.status, mode: p.mode, confirmedByRole: p.confirmedByRole),
              ),
            ],
          ),
          PLine(l['op.relatedOrder'], '${p.orderNumber} · ${p.serviceTitle}'),
          PLine(l['op.partner'], p.partnerName),
          PLine(l['op.type'], l['op.typeOrder']),
          if (direct) PLine(l['pay.method'], p.method == null ? '—' : methodLabel(l, p.method!)),
          PLine(s['finThAmount'], formatTenge(p.amountTenge)),
          if (direct) ...[
            PLine(l['pay.commission'], l['pay.commissionZero']),
            PLine(l['pay.partnerPayout'], l['pay.noPayout']),
            PLine(l['pay.confirmation'], _confirmation(s, l)),
          ] else ...[
            PLine(s['finThCommission'], formatTenge(p.commissionTenge)),
            PLine(l['op.toPartner'], formatTenge(detail.partnerPayableTenge)),
            // Shown only when reversals made the net commission differ from the charged one.
            if (detail.platformCommissionTenge != p.commissionTenge)
              PLine(s['payPlatform'], formatTenge(detail.platformCommissionTenge)),
            PLine(s['payProvider'], p.provider),
          ],
          if (p.discountTenge > 0)
            PLine(p.promoCode == null ? l['op.discount'] : '${l['op.discount']} ${p.promoCode}', formatTenge(p.discountTenge)),
          PLine(s['payRefunded'], formatTenge(p.refundedTenge)),
          PLine(l['op.refundable'], formatTenge(detail.refundableTenge)),
          PLine(l['pay.date'], formatWhen(s.lang, p.createdAt.toLocal())),
          PLine(l['pay.txnNumber'], p.intentId),
          Text(
            direct ? '${l['pay.notice']} ${l['pay.receipt']}' : s['finLedgerNotice'],
            key: const Key('pay-notice'),
            style: ZV31Text.caption.copyWith(color: z.inkMuted),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const Key('pay-copy'),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: p.intentId));
                messenger.showSnackBar(SnackBar(content: Text(l['op.copied'])));
              },
              child: Text(l['pay.copyNumber']),
            ),
          ),
        ],
      ),
    );
  }

  String _confirmation(Strings s, Loc l) {
    final p = detail.payment;
    if (p.confirmedByRole == null) return l['pay.notConfirmed'];
    return [
      l['pay.confirmedBy.${p.confirmedByRole}'],
      if (p.confirmedAt != null) formatWhen(s.lang, p.confirmedAt!.toLocal()),
    ].join(', ');
  }
}

class PaymentReturnsCard extends StatelessWidget {
  const PaymentReturnsCard({super.key, required this.returns, required this.onClose});
  final List<PaymentReturn> returns;

  /// Opens the close (`confirm`) or withdraw dialog for one return.
  final void Function(PaymentReturn item, bool confirm) onClose;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final z = ZV31.of(context);
    return PCard(
      key: const Key('pay-returns'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l['pay.returns'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
          for (final (i, r) in returns.indexed) ...[
            if (i > 0) const Divider(height: 24),
            _item(context, r),
          ],
        ],
      ),
    );
  }

  Widget _item(BuildContext context, PaymentReturn r) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final z = ZV31.of(context);
    String when(DateTime t) => formatWhen(s.lang, t.toLocal());
    final canWrite = AccessScope.can(context, Perm.financeWrite);
    // The server's own rules: close what the business reported, withdraw what it has not fulfilled.
    final close = canWrite && (r.state == 'sent' || r.state == 'rejected');
    final cancel = canWrite && (r.state == 'requested' || r.state == 'rejected');
    return Column(
      key: Key('pay-return-${r.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PLine(s['finThAmount'], formatTenge(r.amountTenge)),
        PLine(l['pay.returns.requestedBy'], '${roleLabel(l, r.requestedByRole)}, ${when(r.createdAt)}'),
        PLine(l['pay.returns.dispute'], l[r.disputeId == null ? 'pay.no' : 'pay.yes']),
        PLine(l['pay.returns.state'], returnStateLabel(l, r.state)),
        if (r.method != null) PLine(l['pay.returns.method'], methodLabel(l, r.method!)),
        if (r.sentAt != null) PLine(l['pay.returns.sentAt'], when(r.sentAt!)),
        if (r.closedAt != null)
          PLine(
            l['pay.returns.closed'],
            '${when(r.closedAt!)}${r.closedByRole == null ? '' : ', ${roleLabel(l, r.closedByRole!)}'}',
          ),
        if ((r.closeNote ?? '').isNotEmpty) PLine(l['pay.returns.note'], r.closeNote!),
        if (r.reason.isNotEmpty) Text(r.reason, style: ZV31Text.body.copyWith(color: z.inkMuted)),
        if (close)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton(
              key: Key('return-close-${r.id}'),
              onPressed: () => onClose(r, true),
              child: Text(l['pay.ret.close']),
            ),
          ),
        if (cancel)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: TextButton(
              key: Key('return-cancel-${r.id}'),
              style: dangerSoftButton(context),
              onPressed: () => onClose(r, false),
              child: Text(l['pay.ret.cancel']),
            ),
          ),
      ],
    );
  }
}

class PaymentHistoryCard extends StatelessWidget {
  const PaymentHistoryCard({super.key, required this.detail});
  final FinancePaymentDetail detail;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final z = ZV31.of(context);
    final direct = detail.payment.mode == 'direct';
    String label(String type) {
      if (direct) return directEventLabel(l, type);
      final key = 'op.ev.${type.replaceFirst('payment.', '')}';
      final v = l[key];
      return v == key ? type : v;
    }

    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l[direct ? 'pay.history' : 'op.history'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
          for (final e in detail.timeline)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_circle_outline, size: 18, color: z.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      [
                        label(e.type),
                        if (e.actorRole != null) roleLabel(l, e.actorRole!),
                        if (e.amountTenge != null) formatTenge(e.amountTenge),
                        formatWhen(s.lang, e.createdAt.toLocal()),
                        if ((e.reason ?? '').isNotEmpty) e.reason!,
                      ].join(' · '),
                      style: ZV31Text.body.copyWith(color: z.ink),
                    ),
                  ),
                ],
              ),
            ),
          if (!direct && detail.settlement.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(s['payEntries'], style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            ),
            for (final leg in detail.settlement) PLine(_legLabel(s, leg.kind), formatTenge(leg.amountTenge)),
          ],
        ],
      ),
    );
  }

  String _legLabel(Strings s, String kind) => switch (kind) {
    'partner_payable' => s['payKindPartner'],
    'platform_commission' => s['payKindCommission'],
    'commission_reversal' => '− ${s['payKindCommission']}',
    'partner_clawback' => s['payKindClawback'],
    _ => kind,
  };
}
