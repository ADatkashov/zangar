import 'package:material_ui/material_ui.dart';

import '../../../config.dart';
import '../../../marketing/ops/links_api.dart';
import '../../../marketing/ops/marketing_ops.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'content_links_fields.dart' show CampaignPicker;
import 'date_field.dart';
import 'option_field.dart';
import 'ops_form.dart';

final _linkCode = RegExp(r'^[a-z0-9][a-z0-9-]{2,39}$');
final _utm = RegExp(r'^[a-z0-9][a-z0-9_-]{0,39}$');
final _ref = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

/// `POST /deep-links`. Category and service targets are picked from the catalog; a promo target is its code.
class LinkForm extends StatefulWidget {
  const LinkForm({super.key, required this.ops});
  final MarketingOps ops;

  @override
  State<LinkForm> createState() => _LinkFormState();
}

class _LinkFormState extends State<LinkForm> {
  final _code = TextEditingController();
  final _promo = TextEditingController();
  final _source = TextEditingController();
  final _medium = TextEditingController();
  final _campaignTag = TextEditingController();
  final _contentTag = TextEditingController();
  String _target = 'home';
  String _ref0 = '';
  String _vertical = '';
  String _city = '';
  String _campaign = '';
  String _expires = '';

  @override
  void dispose() {
    for (final c in [_code, _promo, _source, _medium, _campaignTag, _contentTag]) {
      c.dispose();
    }
    super.dispose();
  }

  static String? _text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() => widget.ops.links.create((
    code: _code.text.trim(),
    target: _target,
    targetRef: !refTargets.contains(_target) ? null : (_target == 'promo' ? _promo.text.trim() : _ref0),
    vertical: _vertical,
    city: _city.isEmpty ? null : _city,
    campaignId: _campaign.isEmpty ? null : _campaign,
    utmSource: _source.text.trim(),
    utmMedium: _medium.text.trim(),
    utmCampaign: _text(_campaignTag),
    utmContent: _text(_contentTag),
    expiresAt: _expires.isEmpty ? null : businessMidnight(_expires),
  ));

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    String? format(RegExp r, String v) => r.hasMatch(v) ? null : l['mk.badCode'];
    return OpsForm(
      title: l['mk.link.create'],
      submitLabel: l['mo.save'],
      submit: _save,
      children: [
        opsField(l, 'link-code', _code, l['mk.link.code'], required: true, max: 40, check: (v) => format(_linkCode, v)),
        opsSelect(
          'link-target',
          l['mk.link.target'],
          _target,
          {for (final t in linkTargets) t: codeLabel(l, 'mk.target', t)},
          (v) => setState(() {
            _target = v!;
            _ref0 = '';
          }),
        ),
        if (_target == 'promo') opsField(l, 'link-promo', _promo, l['mk.link.promoCode'], required: true, max: 64, check: (v) => format(_ref, v)),
        if (_target == 'category' || _target == 'service')
          OptionField(
            key: ValueKey('$_target-$_city'),
            fieldKey: 'link-ref',
            label: l['mk.target.$_target'],
            multi: false,
            required: true,
            load: _target == 'category' ? () => widget.ops.options.categories(l.lang) : () => widget.ops.options.services(_city.isEmpty ? AppConfig.defaultCity : _city),
            selected: _ref0.isEmpty ? const [] : [_ref0],
            onChanged: (v) => setState(() => _ref0 = v.firstOrNull ?? ''),
          ),
        OptionField(
          fieldKey: 'link-vertical',
          label: l['mk.link.vertical'],
          multi: false,
          required: true,
          load: () => widget.ops.options.verticals(l.lang),
          selected: _vertical.isEmpty ? const [] : [_vertical],
          onChanged: (v) => setState(() => _vertical = v.firstOrNull ?? ''),
        ),
        OptionField(
          fieldKey: 'link-city',
          label: l['mo.scope.city'],
          multi: false,
          load: () => widget.ops.options.cities(l.lang),
          selected: _city.isEmpty ? const [] : [_city],
          onChanged: (v) => setState(() {
            _city = v.firstOrNull ?? '';
            if (_target == 'service') _ref0 = '';
          }),
        ),
        CampaignPicker(
          center: widget.ops.center,
          fieldKey: 'link-campaign',
          value: _campaign,
          noneLabel: l['mct.noCampaign'],
          onChanged: (v) => setState(() => _campaign = v),
        ),
        opsField(l, 'link-utm-source', _source, 'utm_source', required: true, max: 40, check: (v) => format(_utm, v)),
        opsField(l, 'link-utm-medium', _medium, 'utm_medium', required: true, max: 40, check: (v) => format(_utm, v)),
        opsField(l, 'link-utm-campaign', _campaignTag, 'utm_campaign', max: 40, check: (v) => format(_utm, v)),
        opsField(l, 'link-utm-content', _contentTag, 'utm_content', max: 40, check: (v) => format(_utm, v)),
        OpsDateField(fieldKey: 'link-expires', label: l['mk.link.expires'], value: _expires, onChanged: (v) => setState(() => _expires = v)),
      ],
    );
  }
}
