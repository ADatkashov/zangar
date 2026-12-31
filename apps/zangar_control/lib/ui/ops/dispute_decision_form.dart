import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../disputes/dispute_cases_api.dart';
import '../../disputes/models.dart';
import '../amount_format.dart';
import '../dispute_v31.dart';
import '../localization/dispute_v31_loc.dart';
import '../localization/loc.dart';
import '../service_editor/service_key.dart';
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

class _CaseDecisionFormState extends State<CaseDecisionForm> with AutomaticKeepAliveClientMixin {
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
    if (raw.isNotEmpty && (refund == null || refund < 1 || refund > _refundable)) {
      setState(() => _error = '${l['op.refundBadAmount']} ${formatTenge(_refundable)}');
      return;
    }
    if (_key == null) {
      final number = widget.detail.orderNumber;
      final head = [
        dv(context, _outcome == 'resolved' ? 'forClient' : 'reject'),
        if (number.isNotEmpty) '${dv(context, 'order')} №$number',
      ].join(' · ');
      final money = _direct
          ? [l['pay.dsp.final'], if (refund != null) '${l['pay.dsp.willRequest']}: ${formatTenge(refund)}'].join('\n')
          : refund == null
          ? '${dv(context, 'confirmFinal')} ${dv(context, 'noRefund')}'
          : '${l['op.dsp.final']}\n${formatTenge(refund)}';
      final back = dv(context, 'back');
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l['op.dsp.confirmTitle'], style: Theme.of(c).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  Text('$head.\n$money', style: Theme.of(c).textTheme.bodyMedium),
                  const SizedBox(height: 20),
                  FilledButton(
                    key: const Key('decide-confirm'),
                    style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                    onPressed: () => Navigator.of(c).pop(true),
                    child: Text(l['op.dsp.confirm']),
                  ),
                  const SizedBox(height: 8),
                  TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(back)),
                ],
              ),
            ),
          ),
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
      if (e is ControlApiException && (e.notFound || e.code == 'invalid_state')) {
        widget.onStale();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final locked = _busy || _key != null;
    final submit = FilledButton(
      key: const Key('decide'),
      style: FilledButton.styleFrom(minimumSize: const Size(200, 56)),
      onPressed: _busy ? null : _submit,
      child: Text(dv(context, 'submit')),
    );
    final refund = _outcome == 'resolved' && _refundable > 0
        ? V31Field(
            label: dv(context, 'refundLabel'),
            child: TextField(
              key: const Key('decide-refund'),
              controller: _refund,
              readOnly: locked,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(hintText: '${dv(context, 'upTo')} ${formatTenge(_refundable)}'),
            ),
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (value, key, label) in [
              ('resolved', 'outcome-resolved', 'forClient'),
              ('rejected', 'outcome-rejected', 'reject'),
            ])
              V31Choice(
                key: Key(key),
                label: dv(context, label),
                selected: _outcome == value,
                onSelected: locked ? null : (_) => setState(() => _outcome = value),
              ),
          ],
        ),
        const SizedBox(height: 12),
        V31Field(
          label: dv(context, 'explain'),
          child: TextField(
            key: const Key('resolution'),
            controller: _resolution,
            readOnly: locked,
            maxLength: 1000,
            minLines: 1,
            maxLines: 4,
            decoration: InputDecoration(hintText: dv(context, 'explainHint'), counterText: ''),
          ),
        ),
        const SizedBox(height: 12),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _error!,
              key: const Key('decide-error'),
              style: ZV31Text.bodyStrong.copyWith(color: ZV31.of(context).dangerFg),
            ),
          ),
        LayoutBuilder(
          builder: (context, c) =>
              refund != null && c.maxWidth >= 400 && MediaQuery.textScalerOf(context).scale(16) <= 20
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: refund),
                    const SizedBox(width: 12),
                    submit,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (refund != null) ...[refund, const SizedBox(height: 12)],
                    submit,
                  ],
                ),
        ),
      ],
    );
  }
}
