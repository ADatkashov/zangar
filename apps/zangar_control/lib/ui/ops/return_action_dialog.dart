import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../finance/finance_api.dart';
import '../amount_format.dart';
import '../localization/loc.dart';
import '../wired/failure.dart';
import 'refund_dialog.dart' show isDefinitiveRejection;

/// Operator closes a sent return ([confirm]) or withdraws a request; a reason is mandatory either way. Pops the updated
/// payment card. An unanswered submit is not repeated blindly: the card is reloaded after the dialog closes.
class ReturnActionDialog extends StatefulWidget {
  const ReturnActionDialog({super.key, required this.api, required this.item, required this.confirm});
  final FinanceApi api;
  final PaymentReturn item;
  final bool confirm;

  @override
  State<ReturnActionDialog> createState() => _ReturnActionDialogState();
}

class _ReturnActionDialogState extends State<ReturnActionDialog> {
  final _reason = TextEditingController();
  bool _busy = false;
  bool _unknown = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l = Loc.of(context);
    final reason = _reason.text.trim();
    if (reason.isEmpty || reason.length > 300) {
      setState(() => _error = l['pay.ret.badReason']);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final d = await (widget.confirm
          ? widget.api.confirmReturn(widget.item.id, reason: reason)
          : widget.api.cancelReturn(widget.item.id, reason: reason));
      if (mounted) Navigator.of(context).pop(d);
    } on Object catch (e) {
      if (!mounted) return;
      final rejected = isDefinitiveRejection(e);
      setState(() {
        _busy = false;
        _unknown = !rejected;
        _error = rejected ? failureText(l, e) : l['pay.ret.unknown'];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final title = l[widget.confirm ? 'pay.ret.close' : 'pay.ret.cancel'];
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${widget.item.orderNumber} · ${formatTenge(widget.item.amountTenge)}'),
            const SizedBox(height: ZSpace.xs),
            Text(l[widget.confirm ? 'pay.ret.closeNote' : 'pay.ret.cancelNote']),
            const SizedBox(height: ZSpace.sm),
            TextField(
              key: const Key('return-reason'),
              controller: _reason,
              readOnly: _busy || _unknown,
              maxLength: 300,
              maxLines: 3,
              decoration: InputDecoration(labelText: l['pay.ret.reason']),
            ),
            if (_error != null)
              Text(_error!, key: const Key('return-error'), style: TextStyle(color: ZangarColors.of(context).danger)),
          ],
        ),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: Text(l['close'])),
          FilledButton(
            key: const Key('return-submit'),
            onPressed: _busy || _unknown ? null : _submit,
            child: Text(title),
          ),
        ],
      ),
    );
  }
}
