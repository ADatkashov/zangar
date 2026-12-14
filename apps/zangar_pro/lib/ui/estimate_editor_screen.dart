import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'strings.dart';

/// Estimate/extra-work editor: priced line items (works and materials) with a server-checked total.
/// The whole-tenge sum is computed here for display; the server recomputes and rejects a mismatch.
class EstimateEditorScreen extends StatefulWidget {
  const EstimateEditorScreen({
    super.key,
    required this.api,
    required this.jobId,
    this.initialTitle = '',
  });
  final JobsApi api;
  final String jobId;
  final String initialTitle;

  @override
  State<EstimateEditorScreen> createState() => _EstimateEditorScreenState();
}

class _EstimateEditorScreenState extends State<EstimateEditorScreen> {
  EstimateKind _kind = EstimateKind.estimate;
  final _title = TextEditingController();
  final _note = TextEditingController();
  final List<EstimateLine> _lines = [];
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _title.text = widget.initialTitle;
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  int get _total => _lines.fold(0, (a, l) => a + l.totalTenge);
  int _subtotal(EstimateLineKind k) =>
      _lines.where((l) => l.kind == k).fold(0, (a, l) => a + l.totalTenge);

  Future<void> _addLine([int? index]) async {
    final line = await showModalBottomSheet<EstimateLine>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _LineSheet(initial: index == null ? null : _lines[index]),
    );
    if (line == null || !mounted) return;
    setState(() {
      if (index == null) {
        _lines.add(line);
      } else {
        _lines[index] = line;
      }
      _error = null;
    });
  }

  void _deleteLine(int index) => setState(() => _lines.removeAt(index));

  Future<void> _send() async {
    if (_busy) return;
    final s = Strings.of(context);
    final title = _title.text.trim();
    setState(() {
      _error = title.isEmpty
          ? s['titleRequired']
          : _lines.isEmpty
          ? s['noLines']
          : _total > 10000000
          ? s['amountInvalid']
          : null;
    });
    if (_error != null) return;
    setState(() => _busy = true);
    try {
      await widget.api.propose(
        widget.jobId,
        kind: _kind,
        title: title,
        amountTenge: _total,
        note: _note.text.trim(),
        lines: List.of(_lines),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on JobsApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.amountMismatch
            ? s['amountInvalid']
            : e.estimatePending
            ? s['priceExists']
            : s['priceFailed'];
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = s['priceFailed'];
      });
    }
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4, top: 2),
    child: Text(text, style: TextStyle(fontSize: 14, color: ZangarColors.of(context).muted)),
  );

  InputDecoration _fieldDeco(BuildContext context) => InputDecoration(
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: ZangarColors.of(context).outline.withValues(alpha: 0.7)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: ZangarColors.of(context).outline.withValues(alpha: 0.7)),
    ),
  );

  Widget _h(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 8),
    child: Text(text, style: TextStyle(fontFamily: 'Manrope', fontSize: 19, fontWeight: FontWeight.w800, color: ZangarColors.of(context).ink)),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 58,
        titleSpacing: 0,
        title: Text(s['createEstimate'], style: TextStyle(fontFamily: 'Manrope', fontSize: 22, fontWeight: FontWeight.w700, color: z.ink)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          _h(context, s['estimateMainInfo']),
          _label(context, s['fieldTitle']),
          TextField(
            key: const Key('est-title'),
            controller: _title,
            decoration: _fieldDeco(context),
          ),
          const SizedBox(height: 10),
          _label(context, s['fieldNote']),
          TextField(
            key: const Key('est-note'),
            controller: _note,
            minLines: 2,
            maxLines: 4,
            decoration: _fieldDeco(context),
          ),
          const SizedBox(height: 12),
          SegmentedButton<EstimateKind>(
            segments: [
              ButtonSegment(
                value: EstimateKind.estimate,
                label: Text(
                  s['kindEstimate'],
                  key: const Key('est-kind-estimate'),
                ),
              ),
              ButtonSegment(
                value: EstimateKind.extra,
                label: Text(s['kindExtra'], key: const Key('est-kind-extra')),
              ),
            ],
            selected: {_kind},
            onSelectionChanged: (v) => setState(() => _kind = v.first),
          ),
          _h(context, s['estimateLines']),
          for (final kind in EstimateLineKind.values) ...[
            if (_lines.any((l) => l.kind == kind)) ...[
              for (var i = 0; i < _lines.length; i++)
                if (_lines[i].kind == kind)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      key: Key('est-line-$i'),
                      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                      decoration: BoxDecoration(
                        color: z.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: z.outline.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(12)),
                            child: Icon(
                              kind == EstimateLineKind.service ? Icons.handyman_outlined : Icons.layers_outlined,
                              color: z.primary,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _lines[i].title,
                                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: z.ink, height: 1.25),
                                ),
                                Text(
                                  '${_lines[i].qty} ${_lines[i].unit} · ${_lines[i].unitPriceTenge} ₸',
                                  style: TextStyle(fontSize: 13.5, color: z.muted, height: 1.3),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${_lines[i].totalTenge} ₸',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: z.ink),
                          ),
                          IconButton(
                            key: Key('est-line-edit-$i'),
                            tooltip: s['editLine'],
                            onPressed: () => _addLine(i),
                            icon: const Icon(Icons.edit_outlined, size: 22),
                          ),
                          IconButton(
                            key: Key('est-line-delete-$i'),
                            tooltip: s['deleteLine'],
                            onPressed: () => _deleteLine(i),
                            icon: const Icon(Icons.delete_outline, size: 22),
                          ),
                        ],
                      ),
                    ),
                  ),
              Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.sm, left: 4, right: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      kind == EstimateLineKind.service
                          ? s['subtotalWorks']
                          : s['subtotalMaterials'],
                      style: t.bodyMedium,
                    ),
                    Text(
                      '${_subtotal(kind)} ₸',
                      style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ],
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              key: const Key('est-add-line'),
              onPressed: _addLine,
              icon: const Icon(Icons.add, size: 24),
              label: Text(s['addLine']),
              style: FilledButton.styleFrom(
                backgroundColor: ProPalette.tile(dark),
                foregroundColor: z.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: t.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: z.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: z.outline.withValues(alpha: 0.5)),
            ),
            child: Wrap(
              spacing: ZSpace.md,
              runSpacing: ZSpace.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(s['estimateTotal'], style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: z.ink)),
                Text(
                  '$_total ₸',
                  key: const Key('est-total'),
                  style: TextStyle(fontFamily: 'Manrope', fontSize: 24, fontWeight: FontWeight.w800, color: z.ink),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: ZSpace.sm),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                key: const Key('est-error'),
                style: t.bodyMedium?.copyWith(
                  color: ZangarColors.of(context).danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            key: const Key('est-send'),
            onPressed: _busy ? null : _send,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: const Color(0xFF05694B),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: t.labelLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            child: Text(_busy ? '…' : s['send']),
          ),
        ),
      ),
    );
  }
}

class _LineSheet extends StatefulWidget {
  const _LineSheet({this.initial});
  final EstimateLine? initial;

  @override
  State<_LineSheet> createState() => _LineSheetState();
}

class _LineSheetState extends State<_LineSheet> {
  late EstimateLineKind _kind =
      widget.initial?.kind ?? EstimateLineKind.service;
  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _qty = TextEditingController(text: '${widget.initial?.qty ?? 1}');
  late final _price = TextEditingController(
    text: widget.initial?.unitPriceTenge.toString() ?? '',
  );
  late String _unit = widget.initial?.unit ?? 'шт';
  String? _titleError, _qtyError, _priceError;

  static const _units = ['шт', 'услуга', 'м', 'компл.'];

  @override
  void dispose() {
    _title.dispose();
    _qty.dispose();
    _price.dispose();
    super.dispose();
  }

  void _save() {
    final s = Strings.of(context);
    final title = _title.text.trim();
    final qty = int.tryParse(_qty.text.replaceAll(RegExp(r'\s'), ''));
    final price = int.tryParse(_price.text.replaceAll(RegExp(r'\s'), ''));
    setState(() {
      _titleError = title.isEmpty ? s['titleRequired'] : null;
      _qtyError = (qty == null || qty < 1 || qty > 100000)
          ? s['amountInvalid']
          : null;
      _priceError = (price == null || price < 1 || price > 10000000)
          ? s['amountInvalid']
          : null;
    });
    if (_titleError != null || _qtyError != null || _priceError != null) return;
    Navigator.pop(
      context,
      EstimateLine(
        kind: _kind,
        title: title,
        qty: qty!,
        unit: _unit,
        unitPriceTenge: price!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    String unitLabel(String u) => switch (u) {
      'услуга' => s['unit_service'],
      'м' => s['unit_m'],
      'компл.' => s['unit_set'],
      _ => s['unit_pcs'],
    };
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          ZSpace.md,
          ZSpace.md,
          ZSpace.md,
          ZSpace.md + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.initial == null ? s['addLine'] : s['editLine'],
                style: t.titleMedium,
              ),
              const SizedBox(height: ZSpace.sm),
              SegmentedButton<EstimateLineKind>(
                segments: [
                  ButtonSegment(
                    value: EstimateLineKind.service,
                    label: Text(
                      s['lineService'],
                      key: const Key('line-kind-service'),
                    ),
                  ),
                  ButtonSegment(
                    value: EstimateLineKind.material,
                    label: Text(
                      s['lineMaterial'],
                      key: const Key('line-kind-material'),
                    ),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (v) => setState(() => _kind = v.first),
              ),
              const SizedBox(height: ZSpace.md),
              TextField(
                key: const Key('line-title'),
                controller: _title,
                decoration: InputDecoration(
                  labelText: s['lineTitle'],
                  errorText: _titleError,
                ),
              ),
              const SizedBox(height: ZSpace.sm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('line-qty'),
                      controller: _qty,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: s['lineQty'],
                        errorText: _qtyError,
                      ),
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: const Key('line-unit'),
                      initialValue: _units.contains(_unit) ? _unit : 'шт',
                      decoration: InputDecoration(labelText: s['lineUnit']),
                      items: [
                        for (final u in _units)
                          DropdownMenuItem(value: u, child: Text(unitLabel(u))),
                      ],
                      onChanged: (v) => setState(() => _unit = v ?? 'шт'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              TextField(
                key: const Key('line-price'),
                controller: _price,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: s['linePrice'],
                  errorText: _priceError,
                ),
              ),
              const SizedBox(height: ZSpace.md),
              FilledButton(
                key: const Key('line-save'),
                onPressed: _save,
                child: Text(s['saveLine']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
