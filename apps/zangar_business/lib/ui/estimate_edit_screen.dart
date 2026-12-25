import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/work_report.dart';
import 'biz_chrome.dart';
import 'price_format.dart' show formatPrice;
import 'biz_colors.dart';
import 'strings.dart';
import 'unsaved_changes_guard.dart';

class _Line {
  _Line(this.kind, {String title = '', int qty = 1, String? unit, int price = 0})
    : title = TextEditingController(text: title),
      qty = TextEditingController(text: '$qty'),
      price = TextEditingController(text: price == 0 ? '' : '$price'),
      unit = unit ?? (kind == 'material' ? 'шт' : 'усл');
  final String kind;
  final TextEditingController title, qty, price;
  final String unit;

  int get qtyValue => int.tryParse(qty.text.trim()) ?? 0;
  int get priceValue => int.tryParse(price.text.trim()) ?? 0;
  int get total => qtyValue * priceValue;
  bool get valid => title.text.trim().isNotEmpty && qtyValue >= 1 && qtyValue <= 100000 && priceValue >= 1 && priceValue <= 10000000;

  void dispose() {
    title.dispose();
    qty.dispose();
    price.dispose();
  }
}

/// «Изменить смету» (ref 25): the company revises an open estimate. Only the validated lines are sent; the total is the sum of
/// qty × unit price computed here and re-checked by the server, which also refuses once the customer has decided.
class EstimateEditScreen extends StatefulWidget {
  const EstimateEditScreen({super.key, required this.api, required this.order, required this.estimate});
  final WorkReportApi api;
  final Order order;
  final OrderEstimate estimate;

  @override
  State<EstimateEditScreen> createState() => _EstimateEditScreenState();
}

class _EstimateEditScreenState extends State<EstimateEditScreen> {
  late final List<_Line> _lines = [
    for (final l in widget.estimate.lines) _Line(l.kind, title: l.title, qty: l.qty, unit: l.unit.isEmpty ? null : l.unit, price: l.unitPriceTenge),
    if (widget.estimate.lines.isEmpty) _Line('service', title: widget.estimate.title, price: widget.estimate.amountTenge),
  ];
  late final _note = TextEditingController(text: widget.estimate.note ?? '');
  late final int _initialLines = _lines.length;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  int get _total => _lines.fold(0, (a, l) => a + l.total);

  Future<void> _save() async {
    if (_busy) return;
    final valid = _lines.isNotEmpty && _lines.every((l) => l.valid) && _total >= 1 && _total <= 10000000;
    if (!valid) {
      setState(() => _error = 'estimateEditInvalid');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final firstTitle = _lines.first.title.text.trim();
    try {
      await widget.api.reviseEstimate(
        widget.order.id,
        widget.estimate.id,
        title: widget.estimate.title.isNotEmpty ? widget.estimate.title : firstTitle,
        amountTenge: _total,
        note: _note.text,
        lines: [for (final l in _lines) EstimateDraftLine(kind: l.kind, title: l.title.text.trim(), qty: l.qtyValue, unit: l.unit, unitPriceTenge: l.priceValue)],
      );
      if (mounted) Navigator.of(context).pop(true);
    } on OrdersApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (e.status) { 403 => 'workNoRights', 404 || 409 => 'estimateEditStale', 422 => 'estimateEditInvalid', _ => 'actionFailed' };
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'actionFailed';
        });
      }
    }
  }

  Widget _field(TextEditingController c, String label, {bool number = false, Key? key, int? maxLength}) => TextField(
    key: key,
    controller: c,
    enabled: !_busy,
    maxLength: maxLength,
    keyboardType: number ? TextInputType.number : null,
    onChanged: (_) => setState(() => _error = null),
    decoration: InputDecoration(labelText: label, counterText: '', isDense: true),
  );

  Widget _lineCard(Strings s, int i, _Line l) => Padding(
    padding: const EdgeInsets.only(top: ZSpace.sm),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: _field(l.title, s['estimateLineTitle'], key: Key('edit-line-title-$i'), maxLength: 120)),
        IconButton(
          key: Key('edit-line-remove-$i'),
          tooltip: s['estimateLineRemove'],
          onPressed: _busy || _lines.length == 1 ? null : () => setState(() => _lines.removeAt(i).dispose()),
          icon: const Icon(Icons.delete_outline),
        ),
      ]),
      const SizedBox(height: ZSpace.xs),
      Row(children: [
        Expanded(child: _field(l.qty, s['estimateQty'], number: true, key: Key('edit-line-qty-$i'), maxLength: 6)),
        const SizedBox(width: ZSpace.sm),
        Expanded(flex: 2, child: _field(l.price, s['estimateUnitPrice'], number: true, key: Key('edit-line-price-$i'), maxLength: 8)),
      ]),
    ]),
  );

  Widget _group(Strings s, String kind, String title, IconData icon, String addLabel) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final idx = [for (var i = 0; i < _lines.length; i++) if (_lines[i].kind == kind) i];
    final sum = idx.fold<int>(0, (a, i) => a + _lines[i].total);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
        decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, color: BizColors.brand, size: 20),
          const SizedBox(width: ZSpace.sm),
          Expanded(child: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
          Text(formatPrice(sum), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        ]),
      ),
      for (final i in idx) _lineCard(s, i, _lines[i]),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          key: Key('edit-add-$kind'),
          onPressed: _busy ? null : () => setState(() => _lines.add(_Line(kind))),
          icon: const Icon(Icons.add, size: 20),
          label: Text(addLabel),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final z = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final number = widget.order.orderNumber;
    return UnsavedChangesGuard(
      controllers: [for (final l in _lines.take(_initialLines)) ...[l.title, l.qty, l.price], _note],
      extraDirty: _lines.length != _initialLines,
      child: Scaffold(
      appBar: BizAppBar(title: Text(s['estimateEditTitle']), subtitle: number.isEmpty ? null : '${s['orderWord']} №$number'),
      body: ListView(
        key: const Key('estimate-edit-form'),
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
        children: [
          ZCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s['estimateDetailsCard'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: ZSpace.sm),
              _group(s, 'service', s['estimateWorks'], Icons.handyman_outlined, s['estimateAddWork']),
              const SizedBox(height: ZSpace.sm),
              _group(s, 'material', s['estimateMaterials'], Icons.layers_outlined, s['estimateAddMaterial']),
              const SizedBox(height: ZSpace.sm),
              _field(_note, s['estimateNoteLabel'], key: const Key('edit-note'), maxLength: 500),
              const SizedBox(height: ZSpace.md),
              Container(
                key: const Key('estimate-edit-total'),
                padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
                decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Expanded(child: Text(s['estimateGrandTotal'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                  Text(formatPrice(_total), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                ]),
              ),
            ]),
          ),
          if (_error != null) ...[
            const SizedBox(height: ZSpace.md),
            Text(s[_error!], key: const Key('estimate-edit-error'), style: theme.textTheme.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: ZSpace.md),
          Text(s['estimateEditNote'], style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.md),
          FilledButton.icon(
            key: const Key('estimate-edit-save'),
            onPressed: _busy ? null : _save,
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            icon: const Icon(Icons.check),
            label: Text(_busy ? '…' : s['estimateEditSave']),
          ),
          const SizedBox(height: ZSpace.sm),
          OutlinedButton(
            key: const Key('estimate-edit-cancel'),
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            child: Text(s['cancel']),
          ),
        ],
      ),
    ));
  }
}
