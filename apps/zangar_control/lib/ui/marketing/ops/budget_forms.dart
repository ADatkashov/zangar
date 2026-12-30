import 'package:material_ui/material_ui.dart';

import '../../../disputes/disputes_api.dart' show HttpDisputesApi;
import '../../../marketing/ops/budget_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'budget_labels.dart';
import 'ops_form.dart';

String? _amount(Loc l, String v, {bool negative = false}) {
  final n = int.tryParse(v);
  return n == null || (!negative && n < 0) ? l['mo.amountInvalid'] : null;
}

/// Campaign names for the pickers; an empty map while loading or when the list cannot be read.
mixin _Campaigns<T extends StatefulWidget> on State<T> {
  Map<String, String> campaigns = const {};

  Future<void> loadCampaigns(MarketingOps ops) async {
    try {
      final r = await ops.center.campaigns(limit: 100);
      if (mounted) setState(() => campaigns = {for (final c in r.page.items) c.id: c.name});
    } catch (_) {
      // The picker stays empty; the form itself reports server errors on submit.
    }
  }
}

/// `PUT /budgets`: one monthly limit for a scope.
class LimitForm extends StatefulWidget {
  const LimitForm({super.key, required this.ops, required this.month});
  final MarketingOps ops;
  final String month;

  @override
  State<LimitForm> createState() => _LimitFormState();
}

class _LimitFormState extends State<LimitForm> with _Campaigns {
  String _scope = 'global';
  String _picked = '';
  final _key = TextEditingController();
  final _amountText = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    loadCampaigns(widget.ops);
  }

  @override
  void dispose() {
    _key.dispose();
    _amountText.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final picker = _scope == 'channel' || _scope == 'campaign';
    return OpsForm(
      title: '${l['mo.budget.set']} · ${widget.month}',
      submitLabel: l['mo.save'],
      submit: () => widget.ops.budget.setLimit(
        scope: _scope,
        key: _scope == 'global' ? '' : (picker ? _picked : _key.text.trim()),
        month: widget.month,
        amount: int.parse(_amountText.text.trim()),
        note: _note.text.trim(),
      ),
      children: [
        opsSelect('limit-scope', l['mo.budget.scope'], _scope, {
          for (final s in const ['global', 'channel', 'city', 'service', 'campaign']) s: l['mo.scope.$s'],
        }, (v) => setState(() {
          _scope = v!;
          _picked = '';
        })),
        if (picker)
          FormField<String>(
            key: ValueKey('$_scope-${campaigns.length}'),
            validator: (_) => _picked.isEmpty ? l['mo.required'] : null,
            builder: (field) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              opsSelect('limit-pick', l['mo.scope.$_scope'], null, _scope == 'channel' ? {for (final c in paidChannels) c: codeLabel(l, 'mcCh', c)} : campaigns,
                  (v) => _picked = v ?? ''),
              if (field.hasError) Text(field.errorText!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ]),
          )
        else if (_scope != 'global')
          opsField(l, 'limit-key', _key, l['mo.key.$_scope'], required: true, max: 40),
        opsField(l, 'limit-amount', _amountText, l['mo.amountTenge'], required: true, keyboard: TextInputType.number, check: (v) => _amount(l, v)),
        opsField(l, 'limit-note', _note, l['mo.note'], max: 300),
      ],
    );
  }
}

/// `POST /spend`: a new entry, or a correction of [original] (which keeps its date, channel, campaign, city and
/// service on the server).
class SpendForm extends StatefulWidget {
  const SpendForm({super.key, required this.ops, this.original});
  final MarketingOps ops;
  final SpendEntry? original;

  @override
  State<SpendForm> createState() => _SpendFormState();
}

class _SpendFormState extends State<SpendForm> with _Campaigns {
  final _idempotency = HttpDisputesApi.requestUuid();
  final _date = TextEditingController(text: isoDate(businessNow()));
  final _amountText = TextEditingController();
  final _city = TextEditingController();
  final _service = TextEditingController();
  final _source = TextEditingController();
  String _channel = '';
  String _campaign = '';

  @override
  void initState() {
    super.initState();
    if (widget.original == null) loadCampaigns(widget.ops);
  }

  @override
  void dispose() {
    for (final c in [_date, _amountText, _city, _service, _source]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, Object> _fields() => {
    'amountTenge': int.parse(_amountText.text.trim()),
    'sourceNote': _source.text.trim(),
    'idempotencyKey': _idempotency,
    'correctsId': ?widget.original?.id,
    if (widget.original == null) ...{
      'spentOn': _date.text.trim(),
      if (_channel.isNotEmpty) 'channel': _channel,
      if (_campaign.isNotEmpty) 'campaignId': _campaign,
      if (_city.text.trim().isNotEmpty) 'city': _city.text.trim(),
      if (_service.text.trim().isNotEmpty) 'service': _service.text.trim(),
    },
  };

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final o = widget.original;
    return OpsForm(
      title: o == null ? l['mo.budget.record'] : '${l['mo.spend.correct']} №${o.id} · ${o.spentOn} · ${tenge(o.amount)}',
      submitLabel: l['mo.save'],
      submit: () => widget.ops.budget.recordSpend(_fields()),
      children: [
        if (o != null) Text(l['mo.spend.correctHint']),
        if (o == null) ...[
          opsField(l, 'spend-date', _date, l['mo.dateIso'], required: true, check: (v) => isIsoDate(v) ? null : l['mo.dateInvalid']),
          FormField<String>(
            validator: (_) => _channel.isEmpty && _campaign.isEmpty ? l['mo.spend.channelNeeded'] : null,
            builder: (field) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              opsSelect('spend-channel', l['mo.channel'], '', {for (final c in paidChannels) c: codeLabel(l, 'mcCh', c)}, (v) => _channel = v ?? '', noneLabel: l['mo.none']),
              if (field.hasError) Text(field.errorText!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ]),
          ),
          KeyedSubtree(
            key: ValueKey(campaigns.length),
            child: opsSelect('spend-campaign', l['mo.scope.campaign'], '', campaigns, (v) => _campaign = v ?? '', noneLabel: l['mo.none']),
          ),
          opsField(l, 'spend-city', _city, l['mo.key.city'], max: 40),
          opsField(l, 'spend-service', _service, l['mo.key.service'], max: 40),
        ],
        opsField(l, 'spend-amount', _amountText, l['mo.amountTenge'], required: true, keyboard: const TextInputType.numberWithOptions(signed: true),
            check: (v) => _amount(l, v, negative: o != null)),
        opsField(l, 'spend-source', _source, l['mo.spend.sourceNote'], required: true, min: 3, max: 300),
      ],
    );
  }
}
