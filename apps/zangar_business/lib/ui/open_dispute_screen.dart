import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'dispute_labels.dart';
import 'price_format.dart';
import 'strings.dart';
import 'unsaved_changes_guard.dart';
import 'v31_company_kit.dart';
import 'v31_work_theme.dart';

const _reasons = ['price', 'quality', 'no_show', 'damage', 'other'];

/// «Открыть спор» (BZ-V3-161): the reason and the description. Pops the dispute the server opened.
class OpenDisputeScreen extends StatefulWidget {
  const OpenDisputeScreen({super.key, required this.api, required this.disputes, required this.order});
  final OrdersApi api;
  final DisputeOpeningApi disputes;
  final Order order;

  @override
  State<OpenDisputeScreen> createState() => _OpenDisputeScreenState();
}

class _OpenDisputeScreenState extends State<OpenDisputeScreen> {
  final _description = TextEditingController();
  String _reason = 'price';
  bool _sending = false;
  bool _empty = false;

  /// The server's refusal; `invalid_state` and `dispute_open` cannot be retried.
  String? _error;
  bool _closed = false;
  List<OrderEstimate> _estimates = const [];

  @override
  void initState() {
    super.initState();
    _loadEstimates();
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _loadEstimates() async {
    try {
      final all = await widget.api.estimates(widget.order.id);
      if (mounted) setState(() => _estimates = all);
    } catch (_) {
      // the form works without the price facts
    }
  }

  Future<void> _send() async {
    final text = _description.text.trim();
    if (text.isEmpty) {
      setState(() => _empty = true);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final dispute = await widget.disputes.openDispute(widget.order.id, reason: _reason, description: text);
      if (mounted) Navigator.of(context).pop(dispute);
    } on OrdersApiException catch (e) {
      _fail(switch (e.code) {
        'dispute_open' => 'disputeAlreadyOpen',
        'invalid_state' => 'disputeNotInProgress',
        _ => e.status == 403 ? 'disputeForbidden' : 'disputeOpenFailed',
      }, closed: e.status == 403 || e.code == 'dispute_open' || e.code == 'invalid_state');
    } catch (_) {
      _fail('disputeOpenFailed');
    }
  }

  void _fail(String key, {bool closed = false}) {
    if (!mounted) return;
    setState(() {
      _sending = false;
      _closed = closed;
      _error = key;
    });
  }

  @override
  Widget build(BuildContext context) => V31WorkTheme(
    child: UnsavedChangesGuard(
      controllers: [_description],
      extraDirty: _reason != 'price',
      child: Builder(builder: _screen),
    ),
  );

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return V31Page(
      title: s['disputeOpenAction'],
      backLabel: s['back'],
      footer: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              Text(s[_error!], key: const Key('open-dispute-error'), style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg)),
              const SizedBox(height: 8),
            ],
            FilledButton(
              key: const Key('open-dispute-send'),
              onPressed: _sending || _closed ? null : _send,
              child: Text(_sending ? '…' : s['disputeOpenAction']),
            ),
          ],
        ),
      ),
      body: ListView(
        key: const Key('open-dispute-screen'),
        padding: const EdgeInsets.fromLTRB(v31Gutter, 8, v31Gutter, 16),
        children: [..._facts(s), ..._fields(s, z)],
      ),
    );
  }

  /// The order and what was agreed or declined, from the server's estimates only.
  List<Widget> _facts(Strings s) {
    final agreed = _estimates.where((e) => e.status == EstimateStatus.approved).fold<int>(0, (a, e) => a + e.amountTenge);
    final declined = _estimates.where((e) => e.status == EstimateStatus.rejected).lastOrNull;
    return [
      if (widget.order.orderNumber.isNotEmpty) V31Fact(s['disputeOrderLabel'], '№${widget.order.orderNumber}'),
      if (agreed > 0) V31Fact(s['disputeAgreed'], formatPrice(agreed), valueKey: const Key('open-dispute-agreed')),
      if (declined != null)
        V31Fact(
          s[declined.extra ? 'disputeExtra' : 'disputeProposed'],
          '${declined.extra ? '+' : ''}${formatPrice(declined.amountTenge)} · ${s['disputeDeclined']}',
          valueKey: const Key('open-dispute-declined'),
        ),
    ];
  }

  List<Widget> _fields(Strings s, ZV31 z) => [
    V31FieldLabel(s['disputeReasonTitle']),
    Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final reason in _reasons)
          ChoiceChip(
            key: Key('open-dispute-reason-$reason'),
            label: Text(disputeChipLabel(s, reason)),
            showCheckmark: false,
            selected: reason == _reason,
            selectedColor: z.primarySoft,
            backgroundColor: z.surface,
            labelStyle: ZV31Text.captionStrong.copyWith(color: reason == _reason ? z.onPrimarySoft : z.ink),
            side: BorderSide(color: reason == _reason ? z.primary : z.controlBorder),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusChip)),
            onSelected: (_) => setState(() => _reason = reason),
          ),
      ],
    ),
    V31FieldLabel(s['disputeDescriptionLabel']),
    TextField(
      key: const Key('open-dispute-description'),
      controller: _description,
      maxLength: 1000,
      minLines: 2,
      maxLines: 6,
      onChanged: (_) {
        if (_empty && _description.text.trim().isNotEmpty) setState(() => _empty = false);
      },
      decoration: InputDecoration(counterText: '', errorText: _empty ? s['disputeDescriptionRequired'] : null),
    ),
  ];
}
