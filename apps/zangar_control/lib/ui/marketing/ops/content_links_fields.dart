import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/options_api.dart';
import '../../localization/loc.dart';
import 'option_field.dart';
import 'ops_form.dart';
import 'ops_load.dart';
import 'ops_widgets.dart';

const maxCampaignOptions = 100;

/// Optional links of a library item: cities, directions (vertical codes) and one campaign.
class ContentLinks {
  ContentLinks({
    List<String> cities = const [],
    List<String> services = const [],
    this.campaignId,
  }) : cities = [...cities],
       services = [...services];

  List<String> cities;
  List<String> services;
  String? campaignId;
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

/// [onChanged] is called after any of the links changed.
List<Widget> contentLinkFields(
  Loc l,
  ContentLinks links,
  MarketingCenterApi center,
  OptionsApi options,
  VoidCallback onChanged,
) => [
  OptionField(
    fieldKey: 'content-cities',
    label: l['mct.cityList'],
    load: () => options.cities(l.lang),
    selected: links.cities,
    onChanged: (v) {
      links.cities = v;
      onChanged();
    },
  ),
  OptionField(
    fieldKey: 'content-services',
    label: l['mct.serviceList'],
    load: () => options.verticals(l.lang),
    selected: links.services,
    onChanged: (v) {
      links.services = v;
      onChanged();
    },
  ),
  Padding(
    padding: const EdgeInsets.only(bottom: ZSpace.xs),
    child: CampaignPicker(
      center: center,
      fieldKey: 'content-campaign',
      value: links.campaignId ?? '',
      noneLabel: l['mct.noCampaign'],
      onChanged: (v) {
        links.campaignId = v;
        onChanged();
      },
    ),
  ),
];
