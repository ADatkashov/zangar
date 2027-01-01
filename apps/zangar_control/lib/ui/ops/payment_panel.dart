import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../admin/access_scope.dart';
import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../finance_display.dart';
import '../finance_v31.dart';
import '../localization/loc.dart';
import '../strings.dart';
import '../wired/failure.dart';
import 'refund_dialog.dart';

/// The side panel of the payments table (frame 127:247052): the record, its history and the refund request.
class PaymentPanel extends StatefulWidget {
  const PaymentPanel({
    super.key,
    required this.api,
    required this.intentId,
    required this.attempt,
    required this.onClose,
    required this.onOpenCard,
    required this.onChanged,
  });
  final FinanceApi api;
  final String intentId;
  final RefundAttempt attempt;
  final VoidCallback onClose;
  final VoidCallback onOpenCard;
  final VoidCallback onChanged;

  @override
  State<PaymentPanel> createState() => _PaymentPanelState();
}

class _PaymentPanelState extends State<PaymentPanel> {
  FinancePaymentDetail? _detail;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await widget.api.payment(widget.intentId);
      if (mounted) setState(() => _detail = d);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _refund(FinancePaymentDetail d) async {
    final done = await showDialog<FinancePaymentDetail>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RefundDialog(
        api: widget.api,
        intentId: widget.intentId,
        refundable: d.refundableTenge,
        attempt: widget.attempt,
        direct: d.payment.mode == 'direct',
      ),
    );
    if (!mounted) return;
    if (done != null) {
      setState(() => _detail = done);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Loc.of(context)[d.payment.mode == 'direct' ? 'pay.refundDone' : 'op.refundDone'])),
      );
    } else {
      await _load(); // an unanswered or rejected attempt: show what the server holds now
    }
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final l = Loc.of(context);
    final d = _detail;
    return Container(
      key: const Key('fin-panel'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: z.surface,
        borderRadius: BorderRadius.circular(z.radiusCard),
        border: Border.all(color: z.divider),
      ),
      child: d == null
          ? _error == null
                ? ZV31Skeleton(label: l['pay.v31.loading'])
                : ZV31State.error(
                    title: l['op.failed'],
                    body: failureText(l, _error!),
                    action: l['retry'],
                    onAction: _load,
                  )
          : _content(context, d),
    );
  }

  Widget _content(BuildContext context, FinancePaymentDetail d) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final l = Loc.of(context);
    final p = d.payment;
    final direct = p.mode == 'direct';
    final canRefund = d.refundableTenge > 0 && (!direct || p.status == 'succeeded' || p.status == 'partially_refunded');
    Widget title(String text) => Semantics(
      header: true,
      child: Text(text, style: ZV31Text.subtitle.copyWith(color: z.ink)),
    );
    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 16,
        children: [
          Text(label, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          Text(value, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
        ],
      ),
    );
    final id = p.intentId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: title('${l['pay.v31.paymentOf']} №${p.orderNumber}')),
                  IconButton(
                    key: const Key('fin-panel-close'),
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    onPressed: widget.onClose,
                    icon: ZV31Icon(ZV31Glyph.close, size: 20, color: z.inkMuted),
                  ),
                ],
              ),
              fact(s['catThStatus'], directAwareStatus(l, p.status, mode: p.mode, confirmedByRole: p.confirmedByRole)),
              fact(l['pay.filter.mode'], direct ? l['pay.v31.direct'] : l['pay.mode.online']),
              fact(l['pay.v31.amount'], formatTenge(p.amountTenge)),
              fact(l['pay.v31.refunded'], formatTenge(p.refundedTenge)),
              fact(l['pay.v31.refundable'], formatTenge(d.refundableTenge)),
              fact(
                l['pay.v31.transaction'],
                id.length > 10 ? '${id.substring(0, 4)}…${id.substring(id.length - 4)}' : id,
              ),
              const SizedBox(height: 8),
              title(l['pay.v31.history']),
              const SizedBox(height: 4),
              for (final e in d.timeline) _event(context, e, direct),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  key: const Key('fin-panel-card'),
                  onPressed: widget.onOpenCard,
                  child: Text(l['pay.v31.openCard']),
                ),
              ),
            ],
          ),
        ),
        if (canRefund && AccessScope.can(context, Perm.financeWrite))
          FilledButton(
            key: const Key('fin-panel-refund'),
            style: FilledButton.styleFrom(
              backgroundColor: z.dangerBg,
              foregroundColor: z.dangerFg,
              minimumSize: const Size(0, 48),
            ),
            onPressed: () => _refund(d),
            child: Text(l[direct ? 'pay.refund' : 'op.refund'], textAlign: TextAlign.center),
          ),
      ],
    );
  }

  Widget _event(BuildContext context, FinanceEvent e, bool direct) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final l = Loc.of(context);
    final name = e.type.replaceFirst('payment.', '');
    final label = direct
        ? directEventLabel(l, e.type)
        : (l['op.ev.$name'] == 'op.ev.$name' ? e.type : l['op.ev.$name']);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ZV31Icon(ZV31Glyph.checkCircle, size: 24, color: z.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: ZV31Text.body.copyWith(color: z.ink)),
          ),
          const SizedBox(width: 8),
          V31Note(formatWhen(s.lang, e.createdAt.toLocal())),
        ],
      ),
    );
  }
}
