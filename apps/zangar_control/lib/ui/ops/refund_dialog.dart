import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/models.dart';
import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../localization/loc.dart';
import '../service_editor/service_key.dart';
import '../wired/failure.dart';

/// The key and payload of a submitted refund whose outcome is unknown. While set, the form is locked and a retry
/// repeats exactly the same request, so money cannot move twice.
class RefundAttempt {
  RefundAttempt();

  static final _byIntent = <String, RefundAttempt>{};

  /// One attempt per payment across screens, so a retry after an unanswered request keeps its key.
  factory RefundAttempt.forIntent(String intentId) => _byIntent.putIfAbsent(intentId, RefundAttempt.new);

  String? key;
  int? amount;
  String? reason;

  void clear() => key = amount = reason = null;
}

/// A definitive answer of the server (nothing moved); timeouts, network errors and 5xx are not.
bool isDefinitiveRejection(Object e) =>
    e is ControlApiException &&
    e.status >= 400 &&
    e.status < 500 &&
    e.status != 408 &&
    e.status != 429;

/// Refund with a mandatory reason and an `Idempotency-Key`. Pops the updated payment card on success.
class RefundDialog extends StatefulWidget {
  const RefundDialog({
    super.key,
    required this.api,
    required this.intentId,
    required this.refundable,
    required this.attempt,
    this.direct = false,
  });

  /// A direct payment: the submit only asks the business to return money.
  final bool direct;
  final FinanceApi api;
  final String intentId;
  final int refundable;
  final RefundAttempt attempt;

  @override
  State<RefundDialog> createState() => _RefundDialogState();
}

class _RefundDialogState extends State<RefundDialog> {
  late final _amount = TextEditingController(
    text: '${widget.attempt.amount ?? widget.refundable}',
  );
  late final _reason = TextEditingController(text: widget.attempt.reason ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l = Loc.of(context);
    final a = widget.attempt;
    if (a.key == null) {
      final amount = int.tryParse(_amount.text.trim());
      final reason = _reason.text.trim();
      if (amount == null || amount < 1 || amount > widget.refundable) {
        setState(
          () => _error =
              '${l['op.refundBadAmount']} ${formatTenge(widget.refundable)}',
        );
        return;
      }
      if (reason.isEmpty || reason.length > 300) {
        setState(() => _error = l['op.refundBadReason']);
        return;
      }
      a
        ..key = newServiceKey()
        ..amount = amount
        ..reason = reason;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final detail = await widget.api.refund(
        widget.intentId,
        idempotencyKey: a.key!,
        reason: a.reason!,
        amountTenge: a.amount,
      );
      a.clear();
      if (mounted) Navigator.of(context).pop(detail);
    } on Object catch (e) {
      final rejected = isDefinitiveRejection(e);
      if (rejected) a.clear();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = rejected
            ? '${l['op.refundRejected']}. ${failureText(l, e)}'
            : l[widget.direct ? 'pay.refundUnknown' : 'op.refundUnknown'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final locked = _busy || widget.attempt.key != null;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(l[widget.direct ? 'pay.refund' : 'op.refund']),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.direct) ...[
              Text(l['pay.refundNote'], key: const Key('refund-direct-note')),
              const SizedBox(height: ZSpace.sm),
            ],
            Text('${l['op.refundable']}: ${formatTenge(widget.refundable)}'),
            const SizedBox(height: ZSpace.sm),
            TextField(
              key: const Key('refund-amount'),
              controller: _amount,
              readOnly: locked,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l['op.refundAmount']),
            ),
            const SizedBox(height: ZSpace.sm),
            TextField(
              key: const Key('refund-reason'),
              controller: _reason,
              readOnly: locked,
              maxLength: 300,
              maxLines: 3,
              decoration: InputDecoration(labelText: l['op.refundReason']),
            ),
            if (_error != null)
              Text(
                _error!,
                key: const Key('refund-error'),
                style: TextStyle(color: ZangarColors.of(context).danger),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(l['close']),
          ),
          FilledButton(
            key: const Key('refund-submit'),
            onPressed: _busy ? null : _submit,
            child: Text(l[widget.direct ? 'pay.refundConfirm' : 'op.refundConfirm']),
          ),
        ],
      ),
    );
  }
}
