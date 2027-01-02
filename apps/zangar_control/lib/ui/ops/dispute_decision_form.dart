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
/// On an order still in progress, upholding the dispute ends the order: completed for the whole amount the operator sets,
/// or cancelled. No refund then.
class CaseDecisionForm extends StatefulWidget {
  const CaseDecisionForm({
    super.key,
    required this.api,
    required this.detail,
    required this.onDecided,
    required this.onStale,
    this.phone = false,
  });
  final DisputeCasesApi api;
  final DisputeCaseDetail detail;
  final ValueChanged<DisputeDecisionResult> onDecided;

  /// The dispute was decided or removed meanwhile.
  final VoidCallback onStale;

  /// Frame 127:245781: short labels, no refund field, and the submit button is pinned by the screen.
  final bool phone;

  @override
  State<CaseDecisionForm> createState() => CaseDecisionFormState();
}

const _short = {'forClient': 'forClientShort', 'reject': 'rejectShort'};

class CaseDecisionFormState extends State<CaseDecisionForm> with AutomaticKeepAliveClientMixin {
  /// The typed decision and its key survive scrolling the card away and back.
  @override
  bool get wantKeepAlive => true;

  String _outcome = 'resolved';
  final _resolution = TextEditingController();
  final _refund = TextEditingController();
  /// complete or cancel; only for an upheld dispute on an order in progress. Nothing is preselected.
  String? _action;
  final _amount = TextEditingController();
  String? _key;
  bool _busy = false;
  String? _error;

  /// The field the shown error belongs to (action, text, amount, refund); null for a server answer.
  String? _invalid;

  @override
  void dispose() {
    _resolution.dispose();
    _refund.dispose();
    _amount.dispose();
    super.dispose();
  }

  bool get _direct => widget.detail.payment?.mode == 'direct';

  int get _refundable => widget.detail.payment?.refundableTenge ?? 0;

  bool get _unfinished => widget.detail.orderStatus == 'in_progress';

  void _fail(String field, String message) => setState(() {
    _invalid = field;
    _error = message;
  });

  void _edited(String field) {
    if (_invalid == field) {
      setState(() {
        _invalid = null;
        _error = null;
      });
    }
  }

  Future<void> _stale() async {
    // The shared dialog sets no width of its own, so a wide console would stretch it.
    final reload = await showDialog<bool>(
      context: context,
      builder: (dialog) {
        final theme = Theme.of(dialog);
        return Theme(
          data: theme.copyWith(
            dialogTheme: theme.dialogTheme.copyWith(constraints: const BoxConstraints(minWidth: 280, maxWidth: 420)),
          ),
          child: ZV31Dialog(
            title: dv(context, 'doneTitle'),
            body: dv(context, 'doneBody'),
            action: dv(context, 'reload'),
            back: dv(context, 'back'),
            onAction: () => Navigator.of(dialog).pop(true),
            onBack: () => Navigator.of(dialog).pop(false),
          ),
        );
      },
    );
    if ((reload ?? false) && mounted) widget.onStale();
  }

  Future<void> submit() async {
    if (_busy || _invalid != null) return;
    final l = Loc.of(context);
    final text = _resolution.text.trim();
    final unfinished = _unfinished;
    final action = unfinished && _outcome == 'resolved' ? _action : null;
    if (unfinished && _outcome == 'resolved' && action == null) {
      _fail('action', dv(context, 'needAction'));
      return;
    }
    if (text.length < 5 || text.length > 1000) {
      _fail('text', l['op.dsp.badResolution']);
      return;
    }
    final amount = action == 'complete' ? int.tryParse(_amount.text.replaceAll(RegExp(r'\s'), '')) : null;
    if (action == 'complete' && (amount == null || amount < 1 || amount > 10000000)) {
      _fail('amount', dv(context, 'badAmount'));
      return;
    }
    final raw = !unfinished && _outcome == 'resolved' ? _refund.text.trim() : '';
    final refund = raw.isEmpty ? null : int.tryParse(raw);
    if (raw.isNotEmpty && (refund == null || refund < 1 || refund > _refundable)) {
      _fail('refund', '${l['op.refundBadAmount']} ${formatTenge(_refundable)}');
      return;
    }
    if (_key == null) {
      final number = widget.detail.orderNumber;
      final head = [
        dv(context, _outcome == 'resolved' ? 'forClient' : 'reject'),
        if (number.isNotEmpty) '${dv(context, 'order')} №$number',
      ].join(' · ');
      final order = number.isEmpty ? '' : '№$number';
      final unfinishedText = [
        dv(context, switch (action) {
          'complete' => 'confirmComplete',
          'cancel' => 'confirmCancel',
          _ => 'confirmKeep',
        }).replaceFirst('{order}', order).replaceFirst('{amount}', formatTenge(amount ?? 0)),
        if (action != null && _refundable > 0) dv(context, 'noMoneyBack'),
      ].join(' ');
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
                  Text(unfinished ? unfinishedText : '$head.\n$money', style: Theme.of(c).textTheme.bodyMedium),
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
      _invalid = null;
    });
    try {
      final result = await widget.api.decide(
        widget.detail.id,
        idempotencyKey: _key!,
        outcome: _outcome,
        resolution: text,
        refundTenge: refund,
        orderAction: action,
        amountTenge: amount,
      );
      if (mounted) widget.onDecided(result);
    } on Object catch (e) {
      if (!mounted) return;
      final rejected = isDefinitiveRejection(e);
      if (rejected) _key = null;
      setState(() {
        // If the reload below fails, the form must not stay frozen.
        _busy = false;
        _error = rejected ? _reason(l, e) : l['op.dsp.unknown'];
      });
      if (e is! ControlApiException) return;
      if (e.code == 'invalid_state' && unfinished) {
        await _stale();
      } else if (e.notFound ||
          const {'invalid_state', 'order_action_required', 'order_action_invalid', 'idempotency_conflict'}.contains(e.code)) {
        widget.onStale();
      }
    }
  }

  String _reason(Loc l, Object e) {
    final own = switch (e is ControlApiException ? e.code : null) {
      'order_action_required' => 'actionRequired',
      'order_action_invalid' => 'actionInvalid',
      'idempotency_conflict' => 'keyConflict',
      // Support may complete only at the amount the client agreed to; another amount needs finance.
      'amount_needs_finance' => 'needsFinance',
      _ => null,
    };
    return own == null ? failureText(l, e) : dv(context, own);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final locked = _busy || _key != null;
    final z = ZV31.of(context);
    final ending = _unfinished && _outcome == 'resolved';
    final button = FilledButton(
      key: const Key('decide'),
      style: FilledButton.styleFrom(minimumSize: const Size(200, 56)),
      onPressed: _busy || _invalid != null ? null : submit,
      child: Text(dv(context, 'submit')),
    );
    Widget? fieldError(String field) => _invalid == field
        ? Text(
            _error!,
            key: const Key('decide-error'),
            style: ZV31Text.caption.copyWith(color: z.dangerFg),
          )
        : null;
    final money = ending && _action == 'complete'
        ? V31Field(
            label: dv(context, 'amountLabel'),
            invalid: _invalid == 'amount',
            child: TextField(
              key: const Key('decide-amount'),
              controller: _amount,
              readOnly: locked,
              keyboardType: TextInputType.number,
              onChanged: (_) => _edited('amount'),
              decoration: InputDecoration(error: fieldError('amount')),
            ),
          )
        : !widget.phone && !_unfinished && _outcome == 'resolved' && _refundable > 0
        ? V31Field(
            label: dv(context, 'refundLabel'),
            invalid: _invalid == 'refund',
            child: TextField(
              key: const Key('decide-refund'),
              controller: _refund,
              readOnly: locked,
              keyboardType: TextInputType.number,
              onChanged: (_) => _edited('refund'),
              decoration: InputDecoration(
                hintText: '${dv(context, 'upTo')} ${formatTenge(_refundable)}',
                error: fieldError('refund'),
              ),
            ),
          )
        : null;
    Widget choices(List<(String, String, String)> options, String? selected, ValueChanged<String> pick) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (value, key, label) in options)
          V31Choice(
            key: Key(key),
            label: dv(context, widget.phone ? (_short[label] ?? label) : label),
            selected: selected == value,
            onSelected: locked ? null : (_) => pick(value),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        choices(
          const [('resolved', 'outcome-resolved', 'forClient'), ('rejected', 'outcome-rejected', 'reject')],
          _outcome,
          (v) => setState(() {
            _outcome = v;
            _invalid = null;
            _error = null;
          }),
        ),
        if (ending) ...[
          const SizedBox(height: 8),
          Text(dv(context, 'orderAction'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          const SizedBox(height: 8),
          choices(
            const [('complete', 'action-complete', 'complete'), ('cancel', 'action-cancel', 'cancelOrder')],
            _action,
            (v) => setState(() {
              _action = v;
              _invalid = null;
              _error = null;
            }),
          ),
          if (fieldError('action') case final error?) ...[const SizedBox(height: 8), error],
        ],
        const SizedBox(height: 12),
        V31Field(
          label: dv(context, widget.phone ? 'explainShort' : 'explain'),
          invalid: _invalid == 'text',
          child: TextField(
            key: const Key('resolution'),
            controller: _resolution,
            readOnly: locked,
            maxLength: 1000,
            minLines: 1,
            maxLines: 4,
            onChanged: (_) => _edited('text'),
            decoration: InputDecoration(hintText: dv(context, 'explainHint'), counterText: '', error: fieldError('text')),
          ),
        ),
        const SizedBox(height: 12),
        if (_error != null && _invalid == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _error!,
              key: const Key('decide-error'),
              style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg),
            ),
          ),
        if (widget.phone)
          money ?? const SizedBox.shrink()
        else
          LayoutBuilder(
          builder: (context, c) =>
              money != null && c.maxWidth >= 400 && MediaQuery.textScalerOf(context).scale(16) <= 20
              ? Row(
                  crossAxisAlignment: _invalid == 'amount' || _invalid == 'refund'
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.end,
                  children: [
                    Expanded(child: money),
                    const SizedBox(width: 12),
                    button,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (money != null) ...[money, const SizedBox(height: 12)],
                    // Without a money field the button keeps its own width on a wide pane (Figma 9417:740260).
                    if (money == null && c.maxWidth >= 400)
                      Align(alignment: AlignmentDirectional.centerStart, child: button)
                    else
                      button,
                  ],
                ),
        ),
      ],
    );
  }
}
