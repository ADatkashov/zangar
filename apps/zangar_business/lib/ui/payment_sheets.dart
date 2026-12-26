import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../payments/payment_models.dart';
import 'biz_colors.dart';
import 'payment_widgets.dart';
import 'price_format.dart';
import 'strings.dart';

typedef ReturnChoice = ({int amountTenge, String reason, String method});

Future<T?> _sheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md + MediaQuery.viewInsetsOf(context).bottom),
      child: child,
    ),
  ),
);

/// Confirmation step before money is marked as received: amount and method (ref 19 sheet composition).
/// Returns the chosen method, or null when dismissed.
Future<String?> showConfirmReceiptSheet(
  BuildContext context, {
  required String orderNumber,
  required int amountTenge,
  required List<String> methods,
  String? selected,
}) => _sheet<String>(
  context,
  _ConfirmSheet(orderNumber: orderNumber, amountTenge: amountTenge, methods: methods, selected: selected),
);

Future<String?> showRejectClaimSheet(BuildContext context) => _sheet<String>(context, const _RejectSheet());

Future<ReturnChoice?> showRecordReturnSheet(BuildContext context, {required int maxTenge, required List<String> methods}) =>
    _sheet<ReturnChoice>(context, _ReturnSheet(maxTenge: maxTenge, methods: methods));

/// Method picker for marking a requested return as sent.
Future<String?> showSendReturnSheet(BuildContext context, {required int amountTenge, required List<String> methods}) =>
    _sheet<String>(context, _SendReturnSheet(amountTenge: amountTenge, methods: methods));

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.label, this.value);
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: payAccent(context), size: 22),
        const SizedBox(height: ZSpace.xs),
        Text(label, style: t.bodyMedium?.copyWith(color: ZangarColors.of(context).muted)),
        Text(value, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text, this.icon);
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(color: payTint(context), shape: BoxShape.circle),
        child: Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(color: BizColors.brand, shape: BoxShape.circle),
            child: Icon(icon, size: 34, color: Colors.white),
          ),
        ),
      ),
      const SizedBox(height: ZSpace.md),
      Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
    ],
  );
}

class _Buttons extends StatelessWidget {
  const _Buttons({required this.submitKey, required this.label, required this.onSubmit});
  final Key submitKey;
  final String label;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: ZSpace.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(key: submitKey, onPressed: onSubmit, child: Text(label, textAlign: TextAlign.center)),
        const SizedBox(height: ZSpace.sm),
        OutlinedButton(key: const Key('pay-sheet-cancel'), onPressed: () => Navigator.pop(context), child: Text(Strings.of(context)['payCancel'])),
      ],
    ),
  );
}

class _MethodChips extends StatelessWidget {
  const _MethodChips({required this.label, required this.methods, required this.selected, required this.onSelected});
  final String label;
  final List<String> methods;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: ZSpace.md),
        Text(label, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: ZSpace.sm),
        Wrap(
          spacing: ZSpace.sm,
          runSpacing: ZSpace.sm,
          children: [
            for (final m in methods)
              ChoiceChip(
                key: Key('pay-method-$m'),
                label: Text(payMethodLabel(s, m)),
                selected: m == selected,
                onSelected: (_) => onSelected(m),
              ),
          ],
        ),
      ],
    );
  }
}

class _ConfirmSheet extends StatefulWidget {
  const _ConfirmSheet({required this.orderNumber, required this.amountTenge, required this.methods, this.selected});
  final String orderNumber;
  final int amountTenge;
  final List<String> methods;
  final String? selected;

  @override
  State<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends State<_ConfirmSheet> {
  late String? _method = widget.selected ?? (widget.methods.length == 1 ? widget.methods.first : null);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      key: const Key('pay-confirm-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(s['payConfirmTitle'], Icons.check),
        const SizedBox(height: ZSpace.sm),
        Text.rich(
          TextSpan(
            children: [
              for (final (i, part) in s['payConfirmBody'].split('{order}').indexed) ...[
                if (i > 0) TextSpan(text: '№${widget.orderNumber}', style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: part),
              ],
            ],
          ),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: ZSpace.md),
        // Ref 19: one lilac panel, two columns split by a hairline.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.lg),
          decoration: BoxDecoration(color: payTint(context), borderRadius: BorderRadius.circular(16)),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(child: _Fact(Icons.account_balance_wallet_outlined, s['payAmount'], formatPrice(widget.amountTenge))),
                VerticalDivider(width: ZSpace.lg, color: ZangarColors.of(context).muted.withValues(alpha: 0.4)),
                Expanded(child: _Fact(Icons.payments_outlined, s['payMethod'], payMethodLabel(s, _method))),
              ],
            ),
          ),
        ),
        _MethodChips(label: s['payActualMethod'], methods: widget.methods, selected: _method, onSelected: (m) => setState(() => _method = m)),
        PayNote(s['payNotBank']),
        _Buttons(submitKey: const Key('pay-confirm-submit'), label: s['payConfirmYes'], onSubmit: _method == null ? null : () => Navigator.pop(context, _method)),
      ],
    );
  }
}

class _RejectSheet extends StatefulWidget {
  const _RejectSheet();

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  final _reason = TextEditingController();
  bool _missing = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(s['payRejectTitle'], Icons.close),
        const SizedBox(height: ZSpace.sm),
        Text(s['payRejectBody'], textAlign: TextAlign.center),
        const SizedBox(height: ZSpace.md),
        TextField(
          key: const Key('pay-reject-reason'),
          controller: _reason,
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(labelText: s['payReason'], hintText: s['payRejectHint'], errorText: _missing ? s['payReasonRequired'] : null),
        ),
        _Buttons(
          submitKey: const Key('pay-reject-submit'),
          label: s['payRejectSubmit'],
          onSubmit: () {
            final reason = _reason.text.trim();
            if (reason.isEmpty) {
              setState(() => _missing = true);
              return;
            }
            Navigator.pop(context, reason);
          },
        ),
      ],
    );
  }
}

class _ReturnSheet extends StatefulWidget {
  const _ReturnSheet({required this.maxTenge, required this.methods});
  final int maxTenge;
  final List<String> methods;

  @override
  State<_ReturnSheet> createState() => _ReturnSheetState();
}

class _ReturnSheetState extends State<_ReturnSheet> {
  late final _amount = TextEditingController(text: '${widget.maxTenge}');
  final _reason = TextEditingController();
  String? _method;
  bool _checked = false;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  int? get _value {
    final v = int.tryParse(_amount.text);
    return v != null && v >= 1 && v <= widget.maxTenge ? v : null;
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(s['payReturnTitle'], Icons.undo),
        const SizedBox(height: ZSpace.sm),
        Text(s['payReturnBody'], textAlign: TextAlign.center),
        const SizedBox(height: ZSpace.md),
        TextField(
          key: const Key('pay-return-amount'),
          controller: _amount,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)],
          decoration: InputDecoration(
            labelText: s['payReturnAmount'],
            errorText: _checked && _value == null ? s['payReturnAmountInvalid'].replaceAll('{max}', '${widget.maxTenge}') : null,
            errorMaxLines: 3,
          ),
        ),
        const SizedBox(height: ZSpace.sm),
        TextField(
          key: const Key('pay-return-reason'),
          controller: _reason,
          maxLength: 500,
          minLines: 1,
          maxLines: 3,
          decoration: InputDecoration(labelText: s['payReason'], errorText: _checked && _reason.text.trim().isEmpty ? s['payReasonRequired'] : null),
        ),
        _MethodChips(label: s['payReturnMethod'], methods: widget.methods, selected: _method, onSelected: (m) => setState(() => _method = m)),
        _Buttons(
          submitKey: const Key('pay-return-submit'),
          label: s['payReturnSubmit'],
          onSubmit: _method == null
              ? null
              : () {
                  setState(() => _checked = true);
                  final value = _value;
                  if (value == null || _reason.text.trim().isEmpty) return;
                  Navigator.pop(context, (amountTenge: value, reason: _reason.text.trim(), method: _method!));
                },
        ),
      ],
    );
  }
}

class _SendReturnSheet extends StatefulWidget {
  const _SendReturnSheet({required this.amountTenge, required this.methods});
  final int amountTenge;
  final List<String> methods;

  @override
  State<_SendReturnSheet> createState() => _SendReturnSheetState();
}

class _SendReturnSheetState extends State<_SendReturnSheet> {
  String? _method;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(s['payReturnSendTitle'], Icons.undo),
        const SizedBox(height: ZSpace.sm),
        Text(s['payReturnBody'], textAlign: TextAlign.center),
        const SizedBox(height: ZSpace.sm),
        PayRow(s['payAmount'], formatPrice(widget.amountTenge), strong: true),
        _MethodChips(label: s['payReturnMethod'], methods: widget.methods, selected: _method, onSelected: (m) => setState(() => _method = m)),
        _Buttons(submitKey: const Key('pay-send-submit'), label: s['payReturnSubmit'], onSubmit: _method == null ? null : () => Navigator.pop(context, _method)),
      ],
    );
  }
}

/// Money may be returned by any method, not only the ones the company accepts.
const returnMethods = paymentMethods;
