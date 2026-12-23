import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'estimate_line_screen.dart';
import 'pro_chrome.dart';
import 'estimate_preview_screen.dart';
import 'pro_kit.dart';
import 'pro_unsaved_guard.dart';
import 'strings.dart';

/// Estimate/extra-work editor: priced line items (works and materials) with a server-checked total.
/// The whole-tenge sum is computed here for display; the server recomputes and rejects a mismatch.
class EstimateEditorScreen extends StatefulWidget {
  const EstimateEditorScreen({
    super.key,
    required this.api,
    required this.jobId,
    this.initialTitle = '',
    this.orderNumber,
    this.job,
    this.onCall,
    this.onDirections,
  });
  final JobsApi api;
  final String jobId;
  final String initialTitle;
  final String? orderNumber;

  /// The job this estimate belongs to (ref 41): when set, sending goes through
  /// the preview screen first. Null keeps the direct send (standalone/tests).
  final Job? job;
  final VoidCallback? onCall;
  final Future<void> Function()? onDirections;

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
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute(
        builder: (_) => EstimateLineScreen(
          initial: index == null ? null : _lines[index],
          orderTitle: _title.text.trim().isEmpty ? widget.initialTitle : _title.text.trim(),
          orderNumber: widget.orderNumber,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (result is EstimateLineDeleted) {
        if (index != null) _lines.removeAt(index);
      } else if (result is EstimateLine) {
        if (index == null) {
          _lines.add(result);
        } else {
          _lines[index] = result;
        }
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
    final job = widget.job;
    if (job != null) {
      final sent = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => EstimatePreviewScreen(
            api: widget.api,
            job: job,
            kind: _kind,
            title: title,
            note: _note.text.trim(),
            lines: List.of(_lines),
            onCall: widget.onCall,
            onDirections: widget.onDirections,
          ),
        ),
      );
      if (sent == true && mounted) Navigator.of(context).pop(true);
      return;
    }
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
  Widget build(BuildContext context) => ProUnsavedGuard(
    listenable: Listenable.merge([_title, _note]),
    isDirty: () =>
        _lines.isNotEmpty ||
        _note.text.trim().isNotEmpty ||
        _title.text != widget.initialTitle,
    child: Builder(builder: _buildForm),
  );

  Widget _buildForm(BuildContext context) {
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
          if (widget.orderNumber != null) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Container(
                decoration: BoxDecoration(
                  color: z.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: z.outline.withValues(alpha: 0.5)),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  // Back to the job this estimate belongs to (the chevron of ref 38).
                  onTap: () => Navigator.of(context).pop(false),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(12)),
                          child: Icon(Icons.build_outlined, color: z.primary, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s['orderNumberTitle'].replaceAll('{n}', widget.orderNumber!),
                                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: z.ink, height: 1.25),
                              ),
                              if (widget.initialTitle.isNotEmpty)
                                Text(
                                  widget.initialTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 13.5, color: z.muted, height: 1.3),
                                ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: z.muted, size: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          _h(context, s['estimateMainInfo']),
          _label(context, s['estTitleLabel']),
          TextField(
            key: const Key('est-title'),
            controller: _title,
            decoration: _fieldDeco(context),
          ),
          const SizedBox(height: 10),
          _label(context, s['estNoteLabel']),
          TextField(
            key: const Key('est-note'),
            controller: _note,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            onChanged: (_) => setState(() {}),
            decoration: _fieldDeco(context).copyWith(counterText: ''),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${_note.text.length}/300',
              style: TextStyle(fontSize: 12.5, color: z.muted),
            ),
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
                                  '${_lines[i].qty} ${_lines[i].unit} · ${ProKit.money(_lines[i].unitPriceTenge)}',
                                  style: TextStyle(fontSize: 13.5, color: z.muted, height: 1.3),
                                ),
                              ],
                            ),
                          ),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                ProKit.money(_lines[i].totalTenge),
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: z.ink),
                              ),
                            ),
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
              const SizedBox(height: 2),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final kind in EstimateLineKind.values)
                  if (_lines.any((l) => l.kind == kind)) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              kind == EstimateLineKind.service
                                  ? s['subtotalWorks']
                                  : s['subtotalMaterials'],
                              style: t.bodyMedium,
                            ),
                          ),
                          Text(
                            ProKit.money(_subtotal(kind)),
                            style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ],
                if (_lines.isNotEmpty) Divider(height: 18, color: z.outline.withValues(alpha: 0.6)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(s['estGrandTotal'], style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: z.ink)),
                    ),
                    Text(
                      ProKit.money(_total),
                      key: const Key('est-total'),
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 24, fontWeight: FontWeight.w800, color: z.primary),
                    ),
                  ],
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
            child: Text(_busy ? '…' : s['estSendApproval']),
          ),
        ),
      ),
    );
  }
}
