import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'estimate_line_tile.dart';
import 'estimate_parts.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// The message for a refused estimate.
String estimateSendError(Strings s, JobsApiException e) => e.amountMismatch
    ? s['amountInvalid']
    : e.estimatePending
    ? s['priceExists']
    : s['priceFailed'];

/// V3.1 «Предпросмотр»: the estimate as the customer will get it. Sends it itself and pops true on success.
class EstimatePreviewScreen extends StatefulWidget {
  const EstimatePreviewScreen({
    super.key,
    required this.api,
    required this.jobId,
    required this.kind,
    required this.title,
    required this.note,
    required this.lines,
  });

  final JobsApi api;
  final String jobId;
  final EstimateKind kind;
  final String title;
  final String note;
  final List<EstimateLine> lines;

  @override
  State<EstimatePreviewScreen> createState() => _EstimatePreviewScreenState();
}

class _EstimatePreviewScreenState extends State<EstimatePreviewScreen> {
  bool _busy = false;
  String? _error;

  int get _total => widget.lines.fold(0, (a, l) => a + l.totalTenge);

  Future<void> _send() async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.propose(
        widget.jobId,
        kind: widget.kind,
        title: widget.title,
        amountTenge: _total,
        note: widget.note,
        lines: widget.lines,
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
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return DockedScaffold(
      appBar: proV31BackAppBar(context, s['estPreviewBar']),
      actions: [
        FilledButton(key: const Key('est-preview-send'), onPressed: _busy ? null : _send, child: Text(_busy ? '…' : s['estSendApproval'])),
        TextButton(
          key: const Key('est-preview-edit'),
          onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
          child: Text(s['estBackToEdit']),
        ),
      ],
      children: [
        Text(widget.title, style: ZV31Text.title.copyWith(color: z.ink)),
        if (widget.note.isNotEmpty) Text(widget.note, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        const SizedBox(height: 8),
        for (final l in widget.lines) AmountRow('${l.title} · ${lineQuantity(s, l)}', ProKit.money(l.totalTenge)),
        const Divider(),
        AmountRow(s['estGrandTotal'], ProKit.money(_total), strong: true),
        const SizedBox(height: 8),
        ZNotice(body: s['estimatePreviewNote']),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(_error!, key: const Key('est-preview-error'), style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg)),
          ),
        ],
      ],
    );
  }
}
