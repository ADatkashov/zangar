import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/models.dart';
import 'estimate_parts.dart';
import 'price_formatting.dart';
import 'pro_kit.dart';
import 'pro_unsaved_guard.dart';
import 'estimate_unit.dart';
import 'strings.dart';

/// Result popped by [EstimateLineSheet] when the master deletes the position.
class EstimateLineDeleted {
  const EstimateLineDeleted();
}

/// V3.1 «Добавить / Изменить позицию», a bottom sheet: kind (new positions), name, quantity, unit, unit price; an
/// existing position also shows its total and can be deleted. Pops an [EstimateLine] (or [EstimateLineDeleted]).
class EstimateLineSheet extends StatefulWidget {
  const EstimateLineSheet({super.key, this.initial});
  final EstimateLine? initial;

  @override
  State<EstimateLineSheet> createState() => _EstimateLineSheetState();
}

class _EstimateLineSheetState extends State<EstimateLineSheet> {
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

  @override
  Widget build(BuildContext context) => ProUnsavedGuard(
    listenable: Listenable.merge([_title, _qty, _price]),
    isDirty: () =>
        _title.text != (widget.initial?.title ?? '') ||
        _qty.text != '${widget.initial?.qty ?? 1}' ||
        _price.text != groupThousands(widget.initial?.unitPriceTenge) ||
        _kind != (widget.initial?.kind ?? EstimateLineKind.service) ||
        _unit != (widget.initial?.unit ?? unitPieces),
    child: Builder(builder: _buildForm),
  );

  Widget _field(BuildContext context, String label, Widget input) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: ZV31Text.microStrong.copyWith(color: z.inkMuted)),
          const SizedBox(height: 6),
          input,
        ],
      ),
    );
  }

  Widget _unitPicker(Strings s, ZV31 z) {
    final value = estimateUnits.contains(_unit) ? _unit : unitPieces;
    return PopupMenuButton<String>(
      key: const Key('line-unit'),
      initialValue: value,
      onSelected: (v) => setState(() => _unit = v),
      position: PopupMenuPosition.under,
      itemBuilder: (_) => [for (final u in estimateUnits) PopupMenuItem(value: u, child: Text(unitLabel(s, u)))],
      child: InputDecorator(
        decoration: InputDecoration(suffixIcon: Icon(Icons.keyboard_arrow_down, color: z.inkMuted)),
        child: Text(unitLabel(s, value), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    // Quantity and unit share a row only while both stay readable.
    final narrow = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final quantity = _field(
      context,
      s['lineQty'],
      TextField(
        key: const Key('line-qty'),
        controller: _qty,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(errorText: _qtyError, errorMaxLines: 3),
      ),
    );
    final unit = _field(context, s['lineUnit'], _unitPicker(s, z));
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(_editing ? s['editLine'] : s['addLine'], style: ZV31Text.title.copyWith(color: z.ink)),
                  ),
                ),
                IconButton(
                  key: const Key('line-close'),
                  tooltip: s['close'],
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: IconButton.styleFrom(backgroundColor: z.surfaceAlt),
                  icon: ZV31Icon(ZV31Glyph.close, size: 20, color: z.ink),
                ),
              ],
            ),
            if (!_editing) ...[
              const SizedBox(height: 8),
              ZV31Segmented<EstimateLineKind>(
                segments: {EstimateLineKind.service: s['lineService'], EstimateLineKind.material: s['lineMaterial']},
                selected: _kind,
                onSelected: (k) => setState(() => _kind = k),
              ),
            ],
            _field(
              context,
              s['lineTitle'],
              TextField(
                key: const Key('line-title'),
                controller: _title,
                inputFormatters: [LengthLimitingTextInputFormatter(120)],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(errorText: _titleError, errorMaxLines: 3),
              ),
            ),
            // The edit sheet of 127:203097 draws no unit: the saved one is kept.
            if (_editing) quantity else if (narrow) ...[quantity, unit] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [Expanded(child: quantity), Expanded(child: unit)],
              ),
            _field(
              context,
              s['linePrice'],
              TextField(
                key: const Key('line-price'),
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: [PriceGroupingFormatter()],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(errorText: _priceError, errorMaxLines: 3),
              ),
            ),
            if (_editing) ...[
              const SizedBox(height: 8),
              AmountRow(s['lineTotal'], ProKit.money(_sum), strong: true, valueKey: const Key('line-sum')),
            ],
            const SizedBox(height: 12),
            FilledButton(key: const Key('line-save'), onPressed: _save, child: Text(s['saveLine'])),
            if (_editing) ...[
              const SizedBox(height: 8),
              FilledButton(
                key: const Key('line-delete'),
                style: softButton(context, danger: true),
                onPressed: () => Navigator.pop(context, const EstimateLineDeleted()),
                child: Text(s['deleteLine']),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Opens the position sheet. It cannot be dragged away: a drag would skip the unsaved-input question.
Future<Object?> showEstimateLineSheet(BuildContext context, {EstimateLine? initial}) => showModalBottomSheet<Object>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  enableDrag: false,
  builder: (_) => EstimateLineSheet(initial: initial),
);
