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

/// The cards of the payment screen (V3.1 127:252950): what the frame draws, no status badge, history or extra rows.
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
          Text(l['op.txn'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
          PLine(l['op.relatedOrder'], '${p.orderNumber} · ${p.serviceTitle}'),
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
            if (detail.platformCommissionTenge != p.commissionTenge) PLine(s['payPlatform'], formatTenge(detail.platformCommissionTenge)),
            PLine(s['payProvider'], p.provider),
          ],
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
    return [l['pay.confirmedBy.${p.confirmedByRole}'], if (p.confirmedAt != null) formatWhen(s.lang, p.confirmedAt!.toLocal())].join(', ');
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
          for (final (i, r) in returns.indexed) ...[if (i > 0) const Divider(height: 24), _item(context, r)],
        ],
      ),
    );
  }

  Widget _item(BuildContext context, PaymentReturn r) {
    final s = Strings.of(context);
    final l = Loc.of(context);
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
        if (r.closedAt != null) PLine(l['pay.returns.closed'], '${when(r.closedAt!)}${r.closedByRole == null ? '' : ', ${roleLabel(l, r.closedByRole!)}'}'),
        if ((r.closeNote ?? '').isNotEmpty) PLine(l['pay.returns.note'], r.closeNote!),
        if (close)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton(key: Key('return-close-${r.id}'), onPressed: () => onClose(r, true), child: Text(l['pay.ret.close'])),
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
