import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../payments/payment_models.dart';
import 'payment_widgets.dart';
import 'price_format.dart';
import 'strings.dart';
import 'v31_company_kit.dart';
import 'v31_work_theme.dart';

typedef ReturnChoice = ({int amountTenge, String reason, String method});

/// Confirmation step before money is marked as received: order, amount and method (BZ-V3-113).
/// Returns the chosen method, or null when dismissed.
Future<String?> showConfirmReceiptSheet(
  BuildContext context, {
  required String orderNumber,
  required int amountTenge,
  required List<String> methods,
  String? selected,
}) => showV31Sheet<String>(
  context,
  _ConfirmSheet(orderNumber: orderNumber, amountTenge: amountTenge, methods: methods, selected: selected),
);

Future<String?> showRejectClaimSheet(BuildContext context) => showV31Sheet<String>(context, const _RejectSheet());

Future<ReturnChoice?> showRecordReturnSheet(BuildContext context, {required int maxTenge, required List<String> methods}) =>
    showV31Sheet<ReturnChoice>(context, _ReturnSheet(maxTenge: maxTenge, methods: methods));

/// Method picker for marking a requested return as sent.
Future<String?> showSendReturnSheet(BuildContext context, {required int amountTenge, required List<String> methods}) =>
    showV31Sheet<String>(context, _SendReturnSheet(amountTenge: amountTenge, methods: methods));

/// The sheets are opened from screens that may not carry the V3.1 theme yet, so each one brings it.
class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.children, this.subtitle});
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: Builder(
      builder: (context) => V31SheetBody(
        title: title,
        closeLabel: Strings.of(context)['payCancel'],
        closeKey: const Key('pay-sheet-cancel'),
        subtitle: subtitle == null ? null : Text(subtitle!),
        children: [const SizedBox(height: 16), ...children],
      ),
    ),
  );
}

/// One method per card; the chosen one is tinted and outlined.
class _Methods extends StatelessWidget {
  const _Methods({required this.methods, required this.selected, required this.onSelected});
  final List<String> methods;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final m in methods)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MergeSemantics(
              child: Semantics(
                inMutuallyExclusiveGroup: true,
                checked: m == selected,
                child: Material(
                  color: m == selected ? z.primarySoft : z.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(z.radiusControl),
                    side: BorderSide(color: m == selected ? z.primary : z.divider),
                  ),
                  child: InkWell(
                    key: Key('pay-method-$m'),
                    borderRadius: BorderRadius.circular(z.radiusControl),
                    onTap: () => onSelected(m),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 64),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        child: Row(
                          children: [
                            Icon(m == selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: m == selected ? z.primary : z.controlBorder),
                            const SizedBox(width: 16),
                            Expanded(child: Text(payMethodLabel(s, m), style: ZV31Text.body.copyWith(color: z.ink))),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Submit extends StatelessWidget {
  const _Submit({required this.submitKey, required this.label, required this.onSubmit, this.danger = false});
  final Key submitKey;
  final String label;
  final VoidCallback? onSubmit;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: FilledButton(
        key: submitKey,
        onPressed: onSubmit,
        style: danger ? FilledButton.styleFrom(backgroundColor: z.dangerBg, foregroundColor: z.dangerFg) : null,
        child: Text(label, textAlign: TextAlign.center),
      ),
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
    return KeyedSubtree(
      key: const Key('pay-confirm-sheet'),
      child: _Sheet(
        title: s['payConfirmTitle'],
        subtitle: [
          if (widget.orderNumber.isNotEmpty) s['payOrderNumber'].replaceAll('{number}', widget.orderNumber),
          formatPrice(widget.amountTenge),
        ].join(' · '),
        children: [
          _Methods(methods: widget.methods, selected: _method, onSelected: (m) => setState(() => _method = m)),
          Builder(builder: (_) => V31Note(s['payConfirmNote'])),
          _Submit(submitKey: const Key('pay-confirm-submit'), label: s['payConfirmYes'], onSubmit: _method == null ? null : () => Navigator.pop(context, _method)),
        ],
      ),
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
    return _Sheet(
      title: s['payRejectTitle'],
      subtitle: s['payRejectBody'],
      children: [
        V31FieldLabel(s['payReason']),
        TextField(
          key: const Key('pay-reject-reason'),
          controller: _reason,
          maxLength: 500,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(hintText: s['payRejectHint'], counterText: '', errorText: _missing ? s['payReasonRequired'] : null),
        ),
        _Submit(
          submitKey: const Key('pay-reject-submit'),
          label: s['payReject'],
          danger: true,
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
    return _Sheet(
      title: s['payReturnTitle'],
      subtitle: s['payReturnFirst'],
      children: [
        V31FieldLabel(s['payReturnAmount']),
        TextField(
          key: const Key('pay-return-amount'),
          controller: _amount,
          keyboardType: TextInputType.number,
          style: ZV31Text.bodyStrong,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)],
          decoration: InputDecoration(
            errorText: _checked && _value == null ? s['payReturnAmountInvalid'].replaceAll('{max}', '${widget.maxTenge}') : null,
            errorMaxLines: 3,
          ),
        ),
        V31FieldLabel(s['payReturnMethod']),
        _Methods(methods: widget.methods, selected: _method, onSelected: (m) => setState(() => _method = m)),
        V31FieldLabel(s['payReason']),
        TextField(
          key: const Key('pay-return-reason'),
          controller: _reason,
          maxLength: 500,
          minLines: 1,
          maxLines: 3,
          style: ZV31Text.bodyStrong,
          decoration: InputDecoration(counterText: '', errorText: _checked && _reason.text.trim().isEmpty ? s['payReasonRequired'] : null),
        ),
        const SizedBox(height: 12),
        Builder(builder: (_) => V31Note(s['payReturnClientConfirms'])),
        _Submit(
          submitKey: const Key('pay-return-submit'),
          label: s['payReturnWrite'],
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
    return _Sheet(
      title: s['payReturnSendTitle'],
      subtitle: s['payReturnBody'],
      children: [
        V31Fact(s['payAmount'], formatPrice(widget.amountTenge)),
        V31FieldLabel(s['payReturnMethod']),
        _Methods(methods: widget.methods, selected: _method, onSelected: (m) => setState(() => _method = m)),
        _Submit(submitKey: const Key('pay-send-submit'), label: s['payReturnSubmit'], onSubmit: _method == null ? null : () => Navigator.pop(context, _method)),
      ],
    );
  }
}

/// Money may be returned by any method, not only the ones the company accepts.
const returnMethods = paymentMethods;
