import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../admin/access_scope.dart';
import '../../finance/finance_api.dart';
import '../../shell/shell_page.dart';
import '../localization/loc.dart';
import '../people_v31.dart';
import 'payment_card_parts.dart';
import '../strings.dart';
import '../wired/failure.dart';
import 'ops_parts.dart';
import 'refund_dialog.dart';
import 'return_action_dialog.dart';
import '../../realtime/live.dart';

/// Payment card (slot 062, ref 031). No client name/phone, payment method, payment-system id, client IP or PDF receipt:
/// the contract has none of them. The refund is shown only with FINANCE_WRITE and a refundable remainder.
class PaymentCardScreen extends StatefulWidget {
  const PaymentCardScreen({super.key, required this.api, required this.intentId});
  final FinanceApi api;
  final String intentId;

  @override
  State<PaymentCardScreen> createState() => _PaymentCardScreenState();
}

class _PaymentCardScreenState extends State<PaymentCardScreen> {
  FinancePaymentDetail? _detail;
  Object? _error;

  /// A refund whose answer never arrived: reopening the dialog must reuse its key and payload.
  late final _pending = RefundAttempt.forIntent(widget.intentId);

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
      builder: (_) =>
          RefundDialog(api: widget.api, intentId: widget.intentId, refundable: d.refundableTenge, attempt: _pending, direct: d.payment.mode == 'direct'),
    );
    if (!mounted) return;
    if (done == null) {
      await _load(); // an unanswered or rejected attempt: show what the server holds now
      return;
    }
    setState(() => _detail = done);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Loc.of(context)[d.payment.mode == 'direct' ? 'pay.refundDone' : 'op.refundDone'])));
  }

  Future<void> _closeReturn(PaymentReturn item, bool confirm) async {
    final done = await showDialog<FinancePaymentDetail>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ReturnActionDialog(api: widget.api, item: item, confirm: confirm),
    );
    if (!mounted) return;
    if (done == null) {
      await _load(); // an unanswered or rejected attempt: show what the server holds now
      return;
    }
    setState(() => _detail = done);
  }

  /// Only a settled direct payment can be asked back; online refunds follow the provider's remainder.
  bool _canRefund(FinancePaymentDetail d) =>
      d.refundableTenge > 0 && (d.payment.mode != 'direct' || d.payment.status == 'succeeded' || d.payment.status == 'partially_refunded');

  Future<void> _refreshLive() => silently(() => widget.api.payment(widget.intentId), (detail) {
    if (!mounted) return;
    setState(() {
      _detail = detail;
      _error = null;
    });
  });

  @override
  Widget build(BuildContext context) => RealtimeRefresh(topics: LiveTopics.finance, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final l = Loc.of(context);
    final d = _detail;
    final error = _error;
    final content = error != null && d == null
        ? ZStateView(
            key: const Key('pay-error'),
            icon: Icons.error_outline,
            title: l['op.failed'],
            message: failureText(l, error),
            actionLabel: l['retry'],
            onAction: _load,
          )
        : d == null
        ? const Padding(padding: EdgeInsets.all(ZSpace.md), child: ZSkeleton(height: 160))
        : PeopleTheme(builder: (context) => _card(context, d));
    // 127:252950: the desktop top bar names the page.
    return ShellPage(
      title: s['finDetails'],
      backKey: const Key('ops-back'),
      builder: (context, inShell) => inShell
          ? Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1184), child: content),
              ),
            )
          : OpsPage(title: s['finDetails'], maxWidth: 1184, child: content),
    );
  }

  /// V3.1 127:252950: the transaction beside its manual returns; one column when there is no room.
  Widget _card(BuildContext context, FinancePaymentDetail d) {
    final l = Loc.of(context);
    final refund = _canRefund(d) && AccessScope.can(context, Perm.financeWrite);
    final side = <Widget>[
      if (d.returns.isNotEmpty) PaymentReturnsCard(returns: d.returns, onClose: _closeReturn),
      if (refund)
        OutlinedButton.icon(
          key: const Key('pay-refund'),
          style: outlineButton(context),
          onPressed: () => _refund(d),
          icon: const Icon(Icons.replay),
          label: Text(l[d.payment.mode == 'direct' ? 'pay.refund' : 'op.refund']),
        ),
    ];
    final transaction = PaymentTransactionCard(detail: d);
    return LayoutBuilder(
      builder: (context, bounds) {
        final split = side.isNotEmpty && bounds.maxWidth >= 760 && MediaQuery.textScalerOf(context).scale(16) <= 20;
        return ListView(
          key: const Key('pay-card'),
          padding: const EdgeInsets.all(24),
          children: split
              ? [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: transaction),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: _stack(side)),
                    ],
                  ),
                ]
              : [
                  _stack([transaction, ...side]),
                ],
        );
      },
    );
  }

  static Widget _stack(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(height: 16), child],
    ],
  );
}
