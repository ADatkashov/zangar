import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/dispute_cases_api.dart';
import '../../disputes/models.dart';
import '../amount_format.dart';
import '../localization/loc.dart';
import '../service_editor/service_key.dart';
import '../strings.dart';
import '../wired/failure.dart';
import 'refund_dialog.dart';

/// Decision with an optional refund (slot 070, ref 176): two outcomes of the contract, explanation 5-1000, one
/// Idempotency-Key per payload. After an unanswered submit the form is locked, so a retry repeats the same request.
/// No «partial» outcome (a partial refund is the amount field) and no draft.
class CaseDecisionForm extends StatefulWidget {
  const CaseDecisionForm({
    super.key,
    required this.api,
    required this.detail,
    required this.onDecided,
    required this.onStale,
  });
  final DisputeCasesApi api;
  final DisputeCaseDetail detail;
  final ValueChanged<DisputeDecisionResult> onDecided;

  /// The dispute was decided or removed meanwhile.
  final VoidCallback onStale;

  @override
  State<CaseDecisionForm> createState() => _CaseDecisionFormState();
}

class _CaseDecisionFormState extends State<CaseDecisionForm>
    with AutomaticKeepAliveClientMixin {
  /// The typed decision and its key survive scrolling the card away and back.
  @override
  bool get wantKeepAlive => true;

  String _outcome = 'resolved';
  final _resolution = TextEditingController();
  final _refund = TextEditingController();
  String? _key;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _resolution.dispose();
    _refund.dispose();
    super.dispose();
  }

  bool get _direct => widget.detail.payment?.mode == 'direct';

  int get _refundable => widget.detail.payment?.refundableTenge ?? 0;

  Future<void> _submit() async {
    if (_busy) return;
    final l = Loc.of(context);
    final text = _resolution.text.trim();
    if (text.length < 5 || text.length > 1000) {
      setState(() => _error = l['op.dsp.badResolution']);
      return;
    }
    final raw = _outcome == 'resolved' ? _refund.text.trim() : '';
    final refund = raw.isEmpty ? null : int.tryParse(raw);
    if (raw.isNotEmpty &&
        (refund == null || refund < 1 || refund > _refundable)) {
      setState(
        () => _error = '${l['op.refundBadAmount']} ${formatTenge(_refundable)}',
      );
      return;
    }
    if (_key == null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          scrollable: true,
          title: Text(l['op.dsp.confirmTitle']),
          content: Text(
            _direct
                ? [l['pay.dsp.final'], if (refund != null) '${l['pay.dsp.willRequest']}: ${formatTenge(refund)}'].join('\n')
                : refund == null
                ? l['op.dsp.final']
                : '${l['op.dsp.final']}\n${formatTenge(refund)}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: Text(l['close']),
            ),
            FilledButton(
              key: const Key('decide-confirm'),
              onPressed: () => Navigator.of(c).pop(true),
              child: Text(l['op.dsp.confirm']),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      _key = newServiceKey();
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.api.decide(
        widget.detail.id,
        idempotencyKey: _key!,
        outcome: _outcome,
        resolution: text,
        refundTenge: refund,
      );
      if (mounted) widget.onDecided(result);
    } on Object catch (e) {
      if (!mounted) return;
      final rejected = isDefinitiveRejection(e);
      if (rejected) _key = null;
      setState(() {
        // If the reload below fails, the form must not stay frozen.
        _busy = false;
        _error = rejected ? failureText(l, e) : l['op.dsp.unknown'];
      });
      if (e is ControlApiException &&
          (e.notFound || e.code == 'invalid_state')) {
        widget.onStale();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = Strings.of(context);
    final l = Loc.of(context);
    final locked = _busy || _key != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: ZSpace.sm,
          runSpacing: ZSpace.sm,
          children: [
            for (final (value, key, label) in [
              ('resolved', 'outcome-resolved', s['outcomeResolved']),
              ('rejected', 'outcome-rejected', s['outcomeRejected']),
            ])
              ChoiceChip(
                key: Key(key),
                label: Text(label),
                selected: _outcome == value,
                onSelected: locked
                    ? null
                    : (_) => setState(() => _outcome = value),
              ),
          ],
        ),
        if (_outcome == 'resolved' && _refundable > 0) ...[
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('decide-refund'),
            controller: _refund,
            readOnly: locked,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l[_direct ? 'pay.dsp.refundOpt' : 'op.dsp.refundOpt'],
              helperText: '≤ ${formatTenge(_refundable)}',
            ),
          ),
        ],
        const SizedBox(height: ZSpace.md),
        TextField(
          key: const Key('resolution'),
          controller: _resolution,
          readOnly: locked,
          maxLength: 1000,
          maxLines: 4,
          decoration: InputDecoration(labelText: s['resolutionLabel']),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: ZSpace.sm),
            child: Text(
              _error!,
              key: const Key('decide-error'),
              style: TextStyle(
                color: ZangarColors.of(context).danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        FilledButton(
          key: const Key('decide'),
          onPressed: _busy ? null : _submit,
          child: Text(s['dspDecide']),
        ),
      ],
    );
  }
}
