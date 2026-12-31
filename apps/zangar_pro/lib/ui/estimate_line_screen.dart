import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'price_formatting.dart';
import 'pro_kit.dart';
import 'pro_unsaved_guard.dart';
import 'estimate_unit.dart';
import 'strings.dart';

/// Result popped by [EstimateLineScreen] when the master deletes the position.
class EstimateLineDeleted {
  const EstimateLineDeleted();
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
    text: groupThousands(widget.initial?.unitPriceTenge),
  );
  late String _unit = widget.initial?.unit ?? unitPieces;
  String? _titleError, _qtyError, _priceError;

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
    setState(() => _qty.text = '${q.clamp(1, maxEstimateQty)}');
  }

  void _save() {
    final s = Strings.of(context);
    final title = _title.text.trim();
    final qty = _qtyValue;
    final price = _priceValue;
    setState(() {
      _titleError = title.isEmpty ? s['titleRequired'] : null;
      _qtyError = (qty == null || qty < 1 || qty > maxEstimateQty) ? s['amountInvalid'] : null;
      _priceError = (price == null || price < 1 || price > maxUnitPriceTenge) ? s['amountInvalid'] : null;
    });
    if (_titleError != null || _qtyError != null || _priceError != null) return;
    Navigator.pop(
      context,
      EstimateLine(kind: _kind, title: title, qty: qty!, unit: _unit, unitPriceTenge: price!, id: widget.initial?.id),
    );
  }

  Widget _totalBar(BuildContext context, Strings s) {
    final z = ZangarColors.of(context);
    final dark = ProKit.dark(context);
    return Container(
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
            color: dark ? ProKit.mintDark : const Color(0xFFE6E2F7),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              s['lineTotal'],
              style: TextStyle(fontFamily: zV31FontFamily, fontSize: 22, fontWeight: FontWeight.w700, color: z.ink),
            ),
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                ProKit.money(_sum),
                key: const Key('line-sum'),
                style: TextStyle(fontFamily: zV31FontFamily, fontSize: 30, fontWeight: FontWeight.w600, color: z.ink),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ProUnsavedGuard(
    listenable: Listenable.merge([_title, _qty, _price]),
    isDirty: () =>
        _title.text != (widget.initial?.title ?? '') ||
        _qty.text != '${widget.initial?.qty ?? 1}' ||
        _price.text != groupThousands(widget.initial?.unitPriceTenge) ||
        _kind != (widget.initial?.kind ?? EstimateLineKind.service) ||
        _unit != (widget.initial?.unit ?? 'шт'),
    child: Builder(builder: _buildForm),
  );

  Widget _buildForm(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final dark = ProKit.dark(context);
    final unitValue = estimateUnits.contains(_unit) ? _unit : 'шт';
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
        for (final u in estimateUnits) PopupMenuItem(value: u, child: Text(unitLabel(s, u))),
      ],
      child: ProFieldBox(
        height: _editing ? 43 : 45,
        padding: const EdgeInsets.only(left: 16, right: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                unitLabel(s, unitValue),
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
        controller: _title, inputFormatters: [LengthLimitingTextInputFormatter(120)],
        height: _editing ? 51 : 46,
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
            ? '${s['lineUnitCostOne']} ${unitLabel(s, unitValue)}.'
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
        inputFormatters: [PriceGroupingFormatter()],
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
                        style: TextStyle(fontFamily: zV31FontFamily, fontSize: 18.5, fontWeight: FontWeight.w700, color: z.ink, height: 1.2),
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
                      Expanded(
                        child: Text(
                          kindLabel,
                          style: TextStyle(fontFamily: zV31FontFamily, fontSize: 19, fontWeight: FontWeight.w700, color: z.ink),
                        ),
                      ),
                    ],
                  ),
                ),
                ...fields,
                const SizedBox(height: 20),
                Container(
                  constraints: const BoxConstraints(minHeight: 57),
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                  decoration: BoxDecoration(color: ProKit.mintOf(context), borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      Expanded(child: Text(s['lineSum'], style: TextStyle(fontSize: 18, color: z.ink))),
                      Flexible(
                        child: Text(
                          ProKit.money(_sum),
                          key: const Key('line-sum'),
                          style: TextStyle(fontFamily: zV31FontFamily, fontSize: 26, fontWeight: FontWeight.w700, color: z.primary),
                        ),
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
                      fontFamily: zV31FontFamily,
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
        _totalBar(context, s),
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
