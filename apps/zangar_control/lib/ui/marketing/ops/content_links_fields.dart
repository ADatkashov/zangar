import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/marketing_center_api.dart';
import '../../localization/loc.dart';
import 'ops_form.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

/// Server formats of city slugs and service codes.
final citySlug = RegExp(r'^[a-z][a-z-]{1,39}$');
final serviceCode = RegExp(r'^[a-z][a-z0-9_-]{1,39}$');

const maxCampaignOptions = 100;

/// Comma separated codes as typed by the operator.
List<String> splitCodes(String text) => [
  for (final part in text.split(','))
    if (part.trim().isNotEmpty) part.trim(),
];

/// Optional links of a library item: cities, services and one campaign.
class ContentLinks {
  ContentLinks({List<String> cities = const [], List<String> services = const [], this.campaignId})
    : cities = TextEditingController(text: cities.join(', ')),
      services = TextEditingController(text: services.join(', '));

  final TextEditingController cities;
  final TextEditingController services;
  String? campaignId;

  void dispose() {
    cities.dispose();
    services.dispose();
  }
}

/// Campaigns by id, for pickers and labels. Only the first page is offered.
class CampaignPicker extends StatelessWidget {
  const CampaignPicker({super.key, required this.center, required this.fieldKey, required this.value, required this.onChanged, required this.noneLabel});
  final MarketingCenterApi center;
  final String fieldKey;
  final String value;
  final ValueChanged<String> onChanged;
  final String noneLabel;

  @override
  Widget build(BuildContext context) => OpsLoad<MktCampaignPage>(
    prefix: '$fieldKey-load',
    compact: true,
    load: () => center.campaigns(limit: maxCampaignOptions),
    builder: (context, d, _) {
      final l = Loc.of(context);
      final names = {for (final c in d.page.items) c.id: c.name};
      // A linked campaign beyond the first page must stay selected, or saving would drop the link.
      if (value.isNotEmpty) names.putIfAbsent(value, () => value);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        opsSelect(fieldKey, l['mct.campaign'], value, names, (v) => onChanged(v ?? ''), noneLabel: noneLabel),
        if (d.page.total > maxCampaignOptions) OpsNote(l['mo.truncated']),
      ]);
    },
  );
}

List<Widget> contentLinkFields(Loc l, ContentLinks links, MarketingCenterApi center, ValueChanged<String> onCampaign) {
  String? Function(String) all(RegExp format) => (v) => splitCodes(v).every(format.hasMatch) && splitCodes(v).length <= 20 ? null : l['mct.badCodes'];
  return [
    opsField(l, 'content-cities', links.cities, l['mct.cities'], check: all(citySlug)),
    opsField(l, 'content-services', links.services, l['mct.services'], check: all(serviceCode)),
    Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.xs),
      child: CampaignPicker(center: center, fieldKey: 'content-campaign', value: links.campaignId ?? '', noneLabel: l['mct.noCampaign'], onChanged: onCampaign),
    ),
  ];
}
