import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'estimate_line_screen.dart';
import 'estimate_line_tile.dart';
import 'estimate_parts.dart';
import 'estimate_preview_screen.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'pro_unsaved_guard.dart';
import 'strings.dart';

/// V3.1 «Смета»: title, priced positions (works and materials), totals; send to the customer or look at the preview
/// first. The whole-tenge sum is computed here for display; the server recomputes and rejects a mismatch.
class EstimateEditorScreen extends StatefulWidget {
  const EstimateEditorScreen({super.key, required this.api, required this.jobId, this.initialTitle = ''});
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

  Future<void> _addLine([int? index]) async {
    final result = await showEstimateLineSheet(context, initial: index == null ? null : _lines[index]);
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

  int _subtotal(EstimateLineKind kind) => _lines.where((l) => l.kind == kind).fold(0, (a, l) => a + l.totalTenge);

  /// The first thing that keeps the draft from being sent, shown under the totals.
  bool _valid() {
    final s = Strings.of(context);
    setState(() {
      _error = _title.text.trim().isEmpty
          ? s['titleRequired']
          : _lines.isEmpty
          ? s['noLines']
          : _total > maxEstimateTotalTenge
          ? s['amountInvalid']
          : null;
    });
    return _error == null;
  }

  Future<void> _preview() async {
    if (_busy || !_valid()) return;
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EstimatePreviewScreen(
          api: widget.api,
          jobId: widget.jobId,
          kind: _kind,
          title: _title.text.trim(),
          note: _note.text.trim(),
          lines: List.of(_lines),
        ),
      ),
    );
    if (sent == true && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _send() async {
    if (_busy || !_valid()) return;
    final s = Strings.of(context);
    setState(() => _busy = true);
    try {
      await widget.api.propose(
        widget.jobId,
        kind: _kind,
        title: _title.text.trim(),
        amountTenge: _total,
        note: _note.text.trim(),
        lines: List.of(_lines),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on JobsApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = estimateSendError(s, e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = s['priceFailed'];
      });
    }
  }

  @override
  Widget build(BuildContext context) => ProUnsavedGuard(
    listenable: Listenable.merge([_title, _note]),
    isDirty: () => _lines.isNotEmpty || _note.text.trim().isNotEmpty || _title.text != widget.initialTitle,
    child: Builder(builder: _buildForm),
  );

  Widget _field(BuildContext context, String label, Widget input) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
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

  Widget _buildForm(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return DockedScaffold(
      appBar: proV31BackAppBar(context, s['estimateTitle']),
      actions: [
        FilledButton(key: const Key('est-send'), onPressed: _busy ? null : _send, child: Text(_busy ? '…' : s['estSendNow'])),
        TextButton(key: const Key('est-preview'), onPressed: _busy ? null : _preview, child: Text(s['estPreviewLink'])),
      ],
      children: [
        ZV31Segmented<EstimateKind>(
          segments: {EstimateKind.estimate: s['kindEstimate'], EstimateKind.extra: s['kindExtra']},
          selected: _kind,
          onSelected: (v) => setState(() => _kind = v),
        ),
        const SizedBox(height: 16),
        _field(
          context,
          s['estTitleLabel'],
          TextField(key: const Key('est-title'), controller: _title, inputFormatters: [LengthLimitingTextInputFormatter(120)]),
        ),
        _field(
          context,
          s['estNoteLabel'],
          TextField(
            key: const Key('est-note'),
            controller: _note,
            minLines: 1,
            maxLines: 4,
            maxLength: 300,
          ),
        ),
        Semantics(header: true, child: Text(s['estPositions'], style: ZV31Text.title.copyWith(color: z.ink))),
        const SizedBox(height: 4),
        for (var i = 0; i < _lines.length; i++) EstimateLineTile(index: i, line: _lines[i], onEdit: () => _addLine(i)),
        const SizedBox(height: 4),
        FilledButton.icon(
          key: const Key('est-add-line'),
          style: softButton(context),
          onPressed: _addLine,
          icon: const Icon(Icons.add),
          label: Text(s['addLine']),
        ),
        const SizedBox(height: 8),
        for (final (kind, label) in [
          (EstimateLineKind.service, 'subtotalWorks'),
          (EstimateLineKind.material, 'subtotalMaterials'),
        ])
          if (_lines.any((l) => l.kind == kind)) AmountRow(s[label], ProKit.money(_subtotal(kind))),
        AmountRow(s['estimateTotal'], ProKit.money(_total), strong: true, valueKey: const Key('est-total')),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(_error!, key: const Key('est-error'), style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg)),
          ),
        ],
      ],
    );
  }
}
