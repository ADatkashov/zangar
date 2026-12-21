import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// Result popped by [EstimateLineScreen] when the master deletes the position.
class EstimateLineDeleted {
  const EstimateLineDeleted();
}

/// Groups typed digits with spaces while typing («25000» -> «25 000»), keeping
/// the cursor after the same digit count; deleting a separator deletes the
/// digit before it instead of getting stuck. Digits only — the parser also
/// strips whitespace.
class _PriceGroupingFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final sel = newValue.selection;
    var digitPos = digits.length;
    if (sel.isValid && sel.start > 0) {
      digitPos = newValue.text
          .substring(0, sel.start)
          .replaceAll(RegExp(r'\D'), '')
          .length;
    }
    final oldDigits = oldValue.text.replaceAll(RegExp(r'\D'), '');
    if (newValue.text.length < oldValue.text.length &&
        digits.length == oldDigits.length &&
        digitPos > 0) {
      digits = digits.substring(0, digitPos - 1) + digits.substring(digitPos);
      digitPos--;
    }
    if (digits.isEmpty) return const TextEditingValue(text: '');
    final grouped = _groupThousands(int.tryParse(digits));
    var offset = 0;
    var seen = 0;
    while (offset < grouped.length && seen < digitPos) {
      if (grouped[offset] != ' ') seen++;
      offset++;
    }
    return TextEditingValue(
      text: grouped,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

/// «12 000» for the price field (refs 39/40 show grouped money; the ₸ itself is
/// the field's suffix, so only digits are grouped here). Empty when no value.
String _groupThousands(int? value) {
  if (value == null) return '';
  final digits = value.abs().toString();
  final buf = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
    buf.write(digits[i]);
  }
  return buf.toString();
}

/// Add / edit one estimate position (refs 39 and 40): kind toggle (add), name, quantity stepper,
/// unit picker, unit price and the computed total. Pops an [EstimateLine] (or [EstimateLineDeleted]).
class EstimateLineScreen extends StatefulWidget {
  const EstimateLineScreen({super.key, this.initial, this.orderTitle, this.orderNumber});
  final EstimateLine? initial;
  final String? orderTitle;
  final String? orderNumber;

  @override
  State<EstimateLineScreen> createState() => _EstimateLineScreenState();
}

class _EstimateLineScreenState extends State<EstimateLineScreen> {
  late EstimateLineKind _kind = widget.initial?.kind ?? EstimateLineKind.service;
  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _qty = TextEditingController(text: '${widget.initial?.qty ?? 1}');
  late final _price = TextEditingController(
    text: _groupThousands(widget.initial?.unitPriceTenge),
  );
  late String _unit = widget.initial?.unit ?? 'шт';
  String? _titleError, _qtyError, _priceError;

  static const _units = ['шт', 'услуга', 'м', 'компл.'];
  bool get _editing => widget.initial != null;

  @override
  void dispose() {
    _title.dispose();
    _qty.dispose();
    _price.dispose();
    super.dispose();
  }

  int? get _qtyValue => int.tryParse(_qty.text.replaceAll(RegExp(r'\s'), ''));
  int? get _priceValue => int.tryParse(_price.text.replaceAll(RegExp(r'\s'), ''));
  int get _sum => (_qtyValue ?? 0) * (_priceValue ?? 0);

  void _step(int d) {
    final q = (_qtyValue ?? 1) + d;
    setState(() => _qty.text = '${q.clamp(1, 100000)}');
  }

  void _save() {
    final s = Strings.of(context);
    final title = _title.text.trim();
    final qty = _qtyValue;
    final price = _priceValue;
    setState(() {
      _titleError = title.isEmpty ? s['titleRequired'] : null;
      _qtyError = (qty == null || qty < 1 || qty > 100000) ? s['amountInvalid'] : null;
      _priceError = (price == null || price < 1 || price > 10000000) ? s['amountInvalid'] : null;
    });
    if (_titleError != null || _qtyError != null || _priceError != null) return;
    Navigator.pop(
      context,
      EstimateLine(kind: _kind, title: title, qty: qty!, unit: _unit, unitPriceTenge: price!, id: widget.initial?.id),
    );
  }

  String _unitLabel(Strings s, String u) => switch (u) {
    'услуга' => s['unit_service'],
    'м' => s['unit_m'],
    'компл.' => s['unit_set'],
    _ => s['unit_pcs'],
  };

  @override
  Widget build(BuildContext context) => ProUnsavedGuard(
    listenable: Listenable.merge([_title, _qty, _price]),
    isDirty: () =>
        _title.text != (widget.initial?.title ?? '') ||
        _qty.text != '${widget.initial?.qty ?? 1}' ||
        _price.text != _groupThousands(widget.initial?.unitPriceTenge) ||
        _kind != (widget.initial?.kind ?? EstimateLineKind.service) ||
        _unit != (widget.initial?.unit ?? 'шт'),
    child: Builder(builder: _buildForm),
  );

  Widget _buildForm(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = ProKit.dark(context);
    final unitValue = _units.contains(_unit) ? _unit : 'шт';
    final kindIcon = _kind == EstimateLineKind.service ? Icons.handyman : Icons.layers_outlined;
    final kindLabel = _kind == EstimateLineKind.service ? s['lineService'] : s['lineMaterial'];

    Widget stepButton(IconData icon, String tip, VoidCallback onTap, {bool boxed = false}) => Semantics(
      button: true,
      label: tip,
      child: InkResponse(
        key: Key(icon == Icons.add ? 'line-qty-plus' : 'line-qty-minus'),
        onTap: onTap,
        radius: 28,
        child: Container(
          width: boxed ? 28 : 40,
          height: boxed ? 28 : 40,
          decoration: boxed
              ? BoxDecoration(
                  color: z.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ProKit.fieldLineOf(context)),
                )
              : BoxDecoration(
                  color: dark ? z.outline.withValues(alpha: 0.3) : const Color(0xFFF1F1F2),
                  shape: BoxShape.circle,
                ),
          child: Icon(icon, size: boxed ? 20 : 26, color: z.primary),
        ),
      ),
    );

    final qtyBox = ProFieldBox(
      height: _editing ? 43 : 45,
      padding: EdgeInsets.symmetric(horizontal: _editing ? 14 : 4),
      child: Row(
        children: [
          if (!_editing) stepButton(Icons.remove, s['qtyDecrease'], () => _step(-1)),
          Expanded(
            child: TextField(
              key: const Key('line-qty'),
              controller: _qty,
              keyboardType: TextInputType.number,
              textAlign: _editing ? TextAlign.start : TextAlign.center,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              style: TextStyle(fontSize: _editing ? 17 : 19, color: z.ink, height: 1.2),
              decoration: const InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
              ),
            ),
          ),
          if (_editing) ...[
            stepButton(Icons.remove, s['qtyDecrease'], () => _step(-1), boxed: true),
            const SizedBox(width: 8),
            stepButton(Icons.add, s['qtyIncrease'], () => _step(1), boxed: true),
          ] else
            stepButton(Icons.add, s['qtyIncrease'], () => _step(1)),
        ],
      ),
    );

    final unitBox = PopupMenuButton<String>(
      key: const Key('line-unit'),
      initialValue: unitValue,
      onSelected: (v) => setState(() => _unit = v),
      position: PopupMenuPosition.under,
      itemBuilder: (_) => [
        for (final u in _units) PopupMenuItem(value: u, child: Text(_unitLabel(s, u))),
      ],
      child: ProFieldBox(
        height: _editing ? 43 : 45,
        padding: const EdgeInsets.only(left: 16, right: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _unitLabel(s, unitValue),
                style: TextStyle(fontSize: _editing ? 17 : 19, color: z.ink, height: 1.2),
              ),
            ),
            Icon(Icons.keyboard_arrow_down, size: 28, color: z.ink),
          ],
        ),
      ),
    );

    final fields = <Widget>[
      ProFieldLabel(_editing ? s['lineTitle'] : s['lineNameShort'], required: true, size: _editing ? 15.5 : 17),
      SizedBox(height: _editing ? 6 : 8),
      ProTextInput(
        fieldKey: const Key('line-title'),
        controller: _title,
        height: _editing ? 43 : 46,
        errorText: _titleError,
        onChanged: (_) => setState(() {}),
        size: _editing ? 17 : 19,
        suffix: _editing && _title.text.isNotEmpty
            ? IconButton(
                tooltip: s['clear'],
                onPressed: () => setState(_title.clear),
                icon: Icon(Icons.close, size: 24, color: z.muted),
              )
            : null,
      ),
      SizedBox(height: _editing ? 12 : 26),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 11,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProFieldLabel(s['lineQty'], required: true, size: _editing ? 15.5 : 17),
                SizedBox(height: _editing ? 6 : 8),
                qtyBox,
                if (_qtyError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(_qtyError!, style: TextStyle(fontSize: 13, color: z.danger)),
                  ),
              ],
            ),
          ),
          SizedBox(width: _editing ? 20 : 14),
          Expanded(
            flex: 10,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProFieldLabel(s['lineUnit'], required: true, size: _editing ? 15.5 : 17),
                SizedBox(height: _editing ? 6 : 8),
                unitBox,
              ],
            ),
          ),
        ],
      ),
      SizedBox(height: _editing ? 12 : 26),
      ProFieldLabel(
        _editing
            ? '${s['lineUnitCostOne']} ${_unitLabel(s, unitValue)}.'
            : s['lineUnitCost'],
        required: true,
        size: _editing ? 15.5 : 17,
      ),
      SizedBox(height: _editing ? 6 : 8),
      ProTextInput(
        fieldKey: const Key('line-price'),
        controller: _price,
        height: _editing ? 43 : 44,
        keyboardType: TextInputType.number,
        size: _editing ? 17 : 19,
        errorText: _priceError,
        inputFormatters: [_PriceGroupingFormatter()],
        onChanged: (_) => setState(() {}),
        suffix: Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Text('₸', style: TextStyle(fontSize: 19, color: z.ink)),
        ),
      ),
    ];

    if (_editing) {
      return ProPushScaffold(
        header: const _EditHeader(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        bottomInset: 44,
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProCta(
              key: const Key('line-save'),
              label: s['lineSaveChanges'],
              icon: Icons.check,
              height: 55,
              radius: 27,
              fontSize: 20,
              onPressed: _save,
            ),
            const SizedBox(height: 14),
            ProCta(
              key: const Key('line-delete'),
              label: s['deleteLine'],
              icon: Icons.delete_outline,
              height: 52,
              radius: 26,
              fontSize: 20,
              outlined: true,
              danger: true,
              onPressed: () => Navigator.pop(context, const EstimateLineDeleted()),
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6, top: 0, bottom: 18),
            child: Row(
              children: [
                const ProIconTile(icon: Icons.handyman, size: 50, circle: true, iconSize: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.orderNumber == null ? s['createEstimate'] : '${s['estimateNo']}${widget.orderNumber}',
                        style: TextStyle(fontFamily: 'Manrope', fontSize: 18.5, fontWeight: FontWeight.w700, color: z.ink, height: 1.2),
                      ),
                      if ((widget.orderTitle ?? '').isNotEmpty)
                        Text(widget.orderTitle!, style: TextStyle(fontSize: 16.5, color: z.muted, height: 1.3)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ProSurface(
            radius: 22,
            padding: const EdgeInsets.fromLTRB(16, 12, 14, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    children: [
                      ProIconTile(icon: kindIcon, size: 40, radius: 12, iconSize: 26),
                      const SizedBox(width: 14),
                      Text(
                        kindLabel,
                        style: TextStyle(fontFamily: 'Manrope', fontSize: 19, fontWeight: FontWeight.w700, color: z.ink),
                      ),
                    ],
                  ),
                ),
                ...fields,
                const SizedBox(height: 20),
                Container(
                  height: 57,
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  decoration: BoxDecoration(color: ProKit.mintOf(context), borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      Expanded(child: Text(s['lineSum'], style: TextStyle(fontSize: 18, color: z.ink))),
                      Text(
                        ProKit.money(_sum),
                        key: const Key('line-sum'),
                        style: TextStyle(fontFamily: 'Manrope', fontSize: 26, fontWeight: FontWeight.w700, color: z.primary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    Widget seg(EstimateLineKind k, IconData icon, String label, Key key) {
      final on = _kind == k;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          key: key,
          onTap: () => setState(() => _kind = k),
          child: Container(
            height: 49,
            decoration: BoxDecoration(
              color: on ? ProKit.ctaOf(context) : null,
              borderRadius: BorderRadius.circular(17),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 30, color: on ? ProKit.onCtaOf(context) : z.ink),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      color: on ? ProKit.onCtaOf(context) : z.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ProPushScaffold(
      header: ProPushHeader(title: s['addLine'], height: 96, titleLeft: 80, arrowLeft: 31, titleSize: 23.3),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
      bottomInset: 60,
      bottom: ProCta(
        key: const Key('line-save'),
        label: s['saveLine'],
        height: 57,
        radius: 24,
        fontSize: 22,
        onPressed: _save,
      ),
      children: [
        Container(
          height: 53,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: dark ? z.outline.withValues(alpha: 0.3) : const Color(0xFFEEEEF0),
            borderRadius: BorderRadius.circular(19),
          ),
          child: Row(
            children: [
              seg(EstimateLineKind.service, Icons.build, s['lineService'], const Key('line-kind-service')),
              seg(EstimateLineKind.material, Icons.layers_outlined, s['lineMaterial'], const Key('line-kind-material')),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ProSurface(
          radius: 24,
          border: false,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: fields),
        ),
        const SizedBox(height: 27),
        Container(
          height: 72,
          padding: const EdgeInsets.fromLTRB(15, 0, 22, 0),
          decoration: BoxDecoration(color: ProKit.mintOf(context), borderRadius: BorderRadius.circular(22)),
          child: Row(
            children: [
              ProIconTile(
                icon: Icons.calculate_outlined,
                size: 48,
                circle: true,
                iconSize: 30,
                color: dark ? ProKit.mintDark : const Color(0xFFD5EFDF),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  s['lineTotal'],
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 22, fontWeight: FontWeight.w700, color: z.ink),
                ),
              ),
              Text(
                ProKit.money(_sum),
                key: const Key('line-sum'),
                style: TextStyle(fontFamily: 'Manrope', fontSize: 30, fontWeight: FontWeight.w600, color: z.ink),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EditHeader extends StatelessWidget {
  const _EditHeader();

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ProPushHeader(title: s['lineEditTitle'], height: 78, titleLeft: 80, arrowLeft: 29, titleSize: 22);
  }
}
