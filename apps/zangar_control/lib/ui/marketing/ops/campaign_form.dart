import 'package:material_ui/material_ui.dart';

import '../../../marketing/ops/audience_api.dart';
import '../../../marketing/ops/campaigns_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../../marketing/ops/ops_http.dart' show opsTime;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'campaign_creative.dart';
import 'date_field.dart';
import 'option_field.dart';
import 'ops_form.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Create a campaign, or edit a draft. Fields this form does not show (partner funding, other audience and creative
/// keys) are sent back unchanged. Partner funding is not offered.
class CampaignForm extends StatefulWidget {
  const CampaignForm({super.key, required this.ops, this.campaign});
  final MarketingOps ops;
  final Campaign? campaign;

  @override
  State<CampaignForm> createState() => _CampaignFormState();
}

/// The inclusive last day of a stored end: midnight means the day before.
String _lastDay(String? end) {
  final at = opsTime(end);
  if (at == null) return '';
  return isoDate(at.hour == 0 && at.minute == 0 ? at.subtract(const Duration(days: 1)) : at);
}

class _CampaignFormState extends State<CampaignForm> {
  late final Campaign? _was = widget.campaign;
  late final _name = TextEditingController(text: _was?.name ?? '');
  late final _link = TextEditingController(text: _was?.landingDeepLink ?? '');
  late final _total = TextEditingController(text: _number(_was?.budgetTotalTenge));
  late final _daily = TextEditingController(text: _number(_was?.budgetDailyTenge));
  late final _creative = CreativeInputs(_was?.creative ?? const {});
  late String _objective = _was?.objective ?? campaignObjectives.first;
  late String _channel = _was?.channel ?? 'push';
  late String _recipients = (_was?.audience['recipients'] as String?) ?? 'CLIENT';
  late bool _automation = _was?.audience['automation'] == true;
  late String _segment = (_was?.audience['segmentId'] as String?) ?? '';
  late List<String> _services = _was?.services ?? const [];
  late List<String> _cities = _was?.cities ?? const [];
  late String _from = opsTime(_was?.startsAt) == null ? '' : isoDate(opsTime(_was?.startsAt)!);
  late String _to = _lastDay(_was?.endsAt);
  late final String _fromWas = _from;
  late final String _toWas = _to;

  static String _number(int? v) => v == null || v == 0 ? '' : '$v';

  @override
  void dispose() {
    for (final c in [_name, _link, _total, _daily]) {
      c.dispose();
    }
    _creative.dispose();
    super.dispose();
  }

  String? _startsAt() => _from == _fromWas && _was != null ? _was.startsAt : (_from.isEmpty ? null : businessMidnight(_from));

  String? _endsAt() {
    if (_to == _toWas && _was != null) return _was.endsAt;
    return _to.isEmpty ? null : businessMidnight(isoDate(DateTime.parse(_to).add(const Duration(days: 1))));
  }

  Future<void> _save() {
    final audience = {...?_was?.audience}
      ..remove('automation')
      ..remove('segmentId')
      ..['recipients'] = _recipients;
    if (_channel == 'push') {
      if (_automation) {
        audience['automation'] = true;
      } else if (_segment.isNotEmpty) {
        audience['segmentId'] = _segment;
      }
    } else {
      audience.addAll({
        for (final k in ['automation', 'segmentId'])
          if (_was?.audience[k] != null) k: _was!.audience[k],
      });
    }
    final link = _link.text.trim();
    final total = int.tryParse(_total.text.trim());
    final daily = int.tryParse(_daily.text.trim());
    final body = <String, Object?>{
      'name': _name.text.trim(),
      'objective': _objective,
      'channel': _channel,
      'services': _services,
      'cities': _cities,
      'audience': audience,
      'creative': _channel == 'push' ? _creative.value() : (_was?.creative ?? const <String, Object?>{}),
      'landingDeepLink': link.isEmpty ? null : link,
      'startsAt': _startsAt(),
      'endsAt': _endsAt(),
      'budgetTotalTenge': total,
      'budgetDailyTenge': daily,
      'fundingSource': ?_was?.fundingSource,
      'partnerId': ?_was?.partnerId,
    };
    return _was == null ? widget.ops.campaigns.create(body) : widget.ops.campaigns.update(_was.id, body);
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    String? amount(String v) => (int.tryParse(v) ?? -1) < 0 ? l['mo.amountInvalid'] : null;
    return OpsForm(
      title: l[_was == null ? 'mk.camp.create' : 'mk.camp.edit'],
      submitLabel: l['mo.save'],
      submit: _save,
      phoneFrame: true,
      children: [
        if (_was != null) OpsNote(l['mk.camp.editNote']),
        opsField(l, 'campaign-name', _name, l['mo.name'], required: true, max: maxCampaignName),
        opsSelect('campaign-objective', l['mk.objective'], _objective, {
          for (final o in campaignObjectives) o: codeLabel(l, 'mk.obj', o),
        }, (v) => _objective = v!),
        opsSelect('campaign-channel', l['mo.channel'], _channel, {
          for (final c in campaignChannels) c: codeLabel(l, 'mcCh', c),
        }, (v) => setState(() => _channel = v!)),
        opsSelect(
          'campaign-recipients',
          l['mk.recipients'],
          _recipients,
          {for (final a in campaignRecipients) a: l['mau.$a']},
          (v) => setState(() {
            _recipients = v!;
            _segment = '';
          }),
        ),
        if (_channel == 'push') ...[
          SwitchListTile(
            key: const Key('campaign-automation'),
            contentPadding: EdgeInsets.zero,
            title: Text(l['mk.camp.automation']),
            subtitle: Text(l['mk.camp.automationNote']),
            value: _automation,
            onChanged: (v) => setState(() => _automation = v),
          ),
          if (!_automation)
            OpsLoad<List<AudienceSegment>>(
              key: ValueKey('campaign-segments-$_recipients'),
              prefix: 'campaign-segments',
              compact: true,
              load: widget.ops.audience.segments,
              builder: (context, all, _) {
                final mine = {
                  for (final s in all)
                    if (s.audience == _recipients) s.id: s.name,
                };
                if (_segment.isNotEmpty) mine.putIfAbsent(_segment, () => _segment);
                return opsSelect('campaign-segment', l['mk.camp.segment'], _segment, mine, (v) => _segment = v ?? '', noneLabel: l['mo.none']);
              },
            ),
          ...creativeFields(l, _creative),
        ],
        OptionField(
          fieldKey: 'campaign-services',
          label: l['mct.serviceList'],
          load: () => directionOptions(widget.ops.options, l.lang),
          selected: _services,
          onChanged: (v) => setState(() => _services = v),
        ),
        OpsNote(l['mk.camp.servicesNote']),
        OptionField(
          fieldKey: 'campaign-cities',
          label: l['mct.cityList'],
          load: () => widget.ops.options.cities(l.lang),
          selected: _cities,
          onChanged: (v) => setState(() => _cities = v),
        ),
        OpsDateField(fieldKey: 'campaign-from', label: l['mk.camp.from'], value: _from, onChanged: (v) => setState(() => _from = v)),
        OpsDateField(fieldKey: 'campaign-to', label: l['mk.camp.to'], value: _to, onChanged: (v) => setState(() => _to = v)),
        opsField(l, 'campaign-total', _total, l['mk.camp.budgetTotal'], keyboard: TextInputType.number, check: amount),
        opsField(l, 'campaign-daily', _daily, l['mk.camp.budgetDaily'], keyboard: TextInputType.number, check: amount),
        opsField(l, 'campaign-link', _link, l['mk.camp.link'], max: 300),
      ],
    );
  }
}
