import 'package:material_ui/material_ui.dart';

import '../../../marketing/ops/options_api.dart';
import '../../../marketing/ops/partner_leads_api.dart';
import '../../localization/loc.dart';
import 'option_field.dart';
import 'ops_form.dart';

/// `POST /partner-leads`.
class PartnerLeadForm extends StatefulWidget {
  const PartnerLeadForm({super.key, required this.api, required this.options});
  final PartnerLeadsApi api;
  final OptionsApi options;

  @override
  State<PartnerLeadForm> createState() => _PartnerLeadFormState();
}

class _PartnerLeadFormState extends State<PartnerLeadForm> {
  String _type = leadTypes.first;
  String _direction = leadDirections.first;
  String _source = leadSources.first;
  String _city = '';
  final _f = {
    for (final k in const ['organisationName', 'contactName', 'contactPhone', 'contactEmail', 'consentNote', 'nextAction', 'nextActionDue'])
      k: TextEditingController(),
  };

  @override
  void dispose() {
    for (final c in _f.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, Object> _fields() => {
    'type': _type,
    'direction': _direction,
    'source': _source,
    'city': _city,
    for (final e in _f.entries)
      if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
  };

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    Widget field(String key, String label, {bool required = false, int? max, TextInputType? keyboard, String? Function(String)? check}) =>
        opsField(l, 'lead-$key', _f[key]!, l[label], required: required, max: max, keyboard: keyboard, check: check);
    return OpsForm(
      title: l['mo.lead.create'],
      submitLabel: l['mo.save'],
      submit: () => widget.api.create(_fields()),
      children: [
        opsSelect('lead-type', l['mo.lead.type'], _type, {for (final t in leadTypes) t: l['mo.ltype.$t']}, (v) => setState(() => _type = v!)),
        opsSelect('lead-direction', l['mo.direction'], _direction, {for (final d in leadDirections) d: l['mo.dir.$d']}, (v) => _direction = v!),
        OptionField(
          fieldKey: 'lead-city',
          label: l['mo.scope.city'],
          multi: false,
          required: true,
          load: () => widget.options.cities(l.lang),
          selected: _city.isEmpty ? const [] : [_city],
          onChanged: (v) => setState(() => _city = v.firstOrNull ?? ''),
        ),
        opsSelect('lead-source', l['mo.lead.source'], _source, {for (final s in leadSources) s: l['mo.lsrc.$s']}, (v) => _source = v!),
        field('organisationName', 'mo.lead.organisation', required: _type != 'individual_specialist', max: 120),
        field('contactName', 'mo.lead.contactName', required: true, max: 120),
        field('contactPhone', 'mo.lead.phone', max: 20, keyboard: TextInputType.phone, check: (v) => RegExp(r'^\+?[0-9 ()-]{7,20}$').hasMatch(v) ? null : l['mo.lead.phoneInvalid']),
        FormField<String>(
          validator: (_) => _f['contactPhone']!.text.trim().isEmpty && _f['contactEmail']!.text.trim().isEmpty ? l['mo.lead.phoneOrEmail'] : null,
          builder: (state) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            field('contactEmail', 'mo.lead.email', max: 254, keyboard: TextInputType.emailAddress),
            if (state.hasError) Text(state.errorText!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ]),
        ),
        field('consentNote', 'mo.lead.consent', required: true, max: 500),
        field('nextAction', 'mo.lead.next', max: 200),
        field('nextActionDue', 'mo.lead.nextDue', check: (v) => isIsoDate(v) ? null : l['mo.dateInvalid']),
        Text(l['mo.lead.privacy']),
      ],
    );
  }
}
