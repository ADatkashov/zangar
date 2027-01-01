import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/work_report.dart';
import 'order_v31.dart';
import 'price_format.dart' show formatPrice;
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

/// «Изменить смету» (BZ-V3-054): the company revises an open estimate, or, without one, proposes a new price. Only the
/// validated lines are sent; the total is the sum of qty × unit price computed here and re-checked by the server, which also
/// refuses once the customer has decided, while another price waits for them, or outside the on-site states.
class EstimateEditScreen extends StatefulWidget {
  const EstimateEditScreen({super.key, required this.api, required this.order, required OrderEstimate this.estimate}) : extra = false;

  /// A new proposal; [extra] preselects «additional work».
  const EstimateEditScreen.propose({super.key, required this.api, required this.order, this.extra = false}) : estimate = null;
  final WorkReportApi api;
  final Order order;
  final OrderEstimate? estimate;
  final bool extra;

  @override
  State<EstimateEditScreen> createState() => _EstimateEditScreenState();
}

class _EstimateEditScreenState extends State<EstimateEditScreen> {
  late final List<_Line> _lines = [
    for (final l in widget.estimate?.lines ?? const <EstimateLine>[]) _Line(l.kind, title: l.title, qty: l.qty, unit: l.unit.isEmpty ? null : l.unit, price: l.unitPriceTenge),
    if (widget.estimate == null) _Line('service'),
    if (widget.estimate case final e? when e.lines.isEmpty) _Line('service', title: e.title, price: e.amountTenge),
  ];
  late final _note = TextEditingController(text: widget.estimate?.note ?? '');
  late final _title = TextEditingController(text: widget.order.serviceTitle);
  late bool _extra = widget.extra;

  /// A refusal that sending again cannot change.
  bool _refused = false;
  late final int _initialLines = _lines.length;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    _note.dispose();
    _title.dispose();
    super.dispose();
  }

  int get _total => _lines.fold(0, (a, l) => a + l.total);

  Future<void> _save() async {
    if (_busy || _refused) return;
    final estimate = widget.estimate;
    final valid = _lines.isNotEmpty && _lines.every((l) => l.valid) && _total >= 1 && _total <= 10000000 &&
        (estimate != null || _title.text.trim().isNotEmpty);
    if (!valid) {
      setState(() => _error = 'estimateEditInvalid');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final lines = [
      for (final l in _lines) EstimateDraftLine(kind: l.kind, title: l.title.text.trim(), qty: l.qtyValue, unit: l.unit, unitPriceTenge: l.priceValue),
    ];
    try {
      if (estimate == null) {
        await widget.api.proposeEstimate(widget.order.id, extra: _extra, title: _title.text.trim(), amountTenge: _total, note: _note.text, lines: lines);
      } else {
        await widget.api.reviseEstimate(
          widget.order.id,
          estimate.id,
          title: estimate.title.isNotEmpty ? estimate.title : lines.first.title,
          amountTenge: _total,
          note: _note.text,
          lines: lines,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on OrdersApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _refused = estimate == null && const {403, 404, 409}.contains(e.status);
        _error = switch ((e.status, e.code)) {
          (403, _) => 'workNoRights',
          (409, 'estimate_pending') => 'estimatePending',
          (404 || 409, _) => estimate == null ? 'estimateProposeState' : 'estimateEditStale',
          (422, _) => 'estimateEditInvalid',
          _ => 'actionFailed',
        };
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

  Widget _field(TextEditingController c, String label, {bool number = false, Key? key, int? maxLength, String? hint}) => Builder(
    builder: (context) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: MergeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: ZV31Text.captionStrong.copyWith(color: ZV31.of(context).inkMuted)),
          const SizedBox(height: 4),
          TextField(
            key: key,
            controller: c,
            enabled: !_busy,
            maxLength: maxLength,
            keyboardType: number ? TextInputType.number : null,
            onChanged: (_) => setState(() => _error = null),
            decoration: InputDecoration(hintText: hint, counterText: ''),
          ),
        ]),
      ),
    ),
  );

  Widget _lineFields(Strings s, int i, _Line l) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _field(l.title, s['estimateLineTitle'], key: Key('edit-line-title-$i'), maxLength: 120),
    Row(children: [
      Expanded(child: _field(l.qty, s['estimateQty'], number: true, key: Key('edit-line-qty-$i'), maxLength: 6)),
      const SizedBox(width: 8),
      Expanded(child: _field(l.price, s['estimateUnitPrice'], number: true, key: Key('edit-line-price-$i'), maxLength: 8)),
    ]),
    if (_lines.length > 1)
      TextButton(
        key: Key('edit-line-remove-$i'),
        onPressed: _busy ? null : () => setState(() => _lines.removeAt(i).dispose()),
        child: Text(s['estimateLineRemove']),
      ),
  ]);

  List<Widget> _group(Strings s, String kind, String title) => [
    OrderHeading(
      title,
      trailing: TextButton(
        key: Key('edit-add-$kind'),
        onPressed: _busy ? null : () => setState(() => _lines.add(_Line(kind))),
        child: Text(s['estimateAdd']),
      ),
    ),
    for (var i = 0; i < _lines.length; i++)
      if (_lines[i].kind == kind) _lineFields(s, i, _lines[i]),
  ];

  /// BZ-V3-054: the lines by kind, the comment and the running total.
  @override
  Widget build(BuildContext context) => UnsavedChangesGuard(
    controllers: [for (final l in _lines.take(_initialLines)) ...[l.title, l.qty, l.price], _note, _title],
    extraDirty: _lines.length != _initialLines || _extra != widget.extra,
    child: OrderFlowScaffold(
      backKey: const Key('estimate-edit-cancel'),
      footer: [
        Builder(
          builder: (context) => FilledButton(
            key: const Key('estimate-edit-save'),
            onPressed: _busy || _refused ? null : _save,
            child: Text(_busy ? '…' : Strings.of(context)[widget.estimate == null ? 'estimateProposeSend' : 'estimateEditSave']),
          ),
        ),
      ],
      body: Builder(builder: _body),
    ),
  );

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return ListView(
      key: const Key('estimate-edit-form'),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      children: [
        if (widget.estimate == null) ...[
          Semantics(header: true, child: Text(s['estimateProposeAction'], style: ZV31Text.title.copyWith(color: z.ink))),
          const SizedBox(height: 12),
          ZV31Segmented<bool>(
            segments: {false: s['estimateKind'], true: s['estimateExtra']},
            selected: _extra,
            onSelected: (v) => setState(() => _extra = v),
          ),
          _field(_title, s['estimateProposeTitle'], key: const Key('propose-title'), maxLength: 120),
        ],
        ..._group(s, 'service', s['estimateWorks']),
        ..._group(s, 'material', s['estimateMaterials']),
        const SizedBox(height: 8),
        _field(_note, s['estimateNoteLabel'], key: const Key('edit-note'), maxLength: 500, hint: s['estimateNoteOptional']),
        Padding(
          key: const Key('estimate-edit-total'),
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            Expanded(child: Text(s['estimateGrandTotal'], style: ZV31Text.subtitle.copyWith(color: z.ink))),
            Text(formatPrice(_total), style: ZV31Text.title.copyWith(color: z.ink)),
          ]),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(s[_error!], key: const Key('estimate-edit-error'), style: ZV31Text.body.copyWith(color: z.dangerFg)),
          ),
        Text(s[widget.estimate == null ? 'estimateProposeNote' : 'estimateEditNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    );
  }
}
