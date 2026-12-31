import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/content_api.dart';
import '../../../marketing/ops/options_api.dart';
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'content_links_fields.dart';
import 'option_field.dart';
import 'ops_form.dart';
import 'ops_widgets.dart';

/// Server filters of the library; every change applies at once.
class ContentFilters extends StatefulWidget {
  const ContentFilters({
    super.key,
    required this.center,
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final MarketingCenterApi center;
  final OptionsApi options;
  final ContentFilter value;
  final ValueChanged<ContentFilter> onChanged;

  @override
  State<ContentFilters> createState() => _ContentFiltersState();
}

class _ContentFiltersState extends State<ContentFilters> {
  void _set({
    String? type,
    String? status,
    String? city,
    String? service,
    String? campaignId,
    String? from,
    String? to,
  }) {
    final v = widget.value;
    widget.onChanged((
      type: type ?? v.type,
      status: status ?? v.status,
      city: city ?? v.city,
      service: service ?? v.service,
      campaignId: campaignId ?? v.campaignId,
      from: from ?? v.from,
      to: to ?? v.to,
    ));
  }

  Widget _date(Loc l, String key, String label, String value, ValueChanged<String> set) => InputChip(
    key: Key(key),
    label: Text(value.isEmpty ? label : '$label: ${shortDate(DateTime.parse(value))}'),
    onDeleted: value.isEmpty ? null : () => set(''),
    deleteButtonTooltipMessage: l['mct.clear'],
    onPressed: () async {
      final picked = await showDatePicker(
        context: context,
        initialDate: value.isEmpty ? DateTime.now() : DateTime.parse(value),
        firstDate: DateTime(2020),
        lastDate: DateTime(2100),
      );
      if (picked != null && mounted) set(isoDate(picked));
    },
  );

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final v = widget.value;
    Widget pick(
      String key,
      String label,
      String value,
      OptionLoader load,
      ValueChanged<String> set,
    ) => SizedBox(
      width: 260,
      child: OptionField(
        key: ValueKey('$key-$value'),
        fieldKey: key,
        label: label,
        multi: false,
        load: load,
        selected: value.isEmpty ? const [] : [value],
        onChanged: (v) => set(v.firstOrNull ?? ''),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        OpsChips(
          prefix: 'content-status',
          values: {
            '': l['mo.all'],
            for (final s in contentStatuses) s: codeLabel(l, 'mct.status', s),
          },
          selected: v.status,
          onSelected: (s) => _set(status: s),
        ),
        // The rest is folded away so the list stays in reach on a phone.
        ExpansionTile(
          key: const Key('content-filters'),
          tilePadding: EdgeInsets.zero,
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          title: Text(l['mct.filters']),
          children: [
            OpsChips(
              prefix: 'content-type',
              values: {
                '': l['mct.allTypes'],
                for (final t in contentTypes) t: codeLabel(l, 'mct.type', t),
              },
              selected: v.type,
              onSelected: (t) => _set(type: t),
            ),
            const SizedBox(height: ZSpace.sm),
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                pick(
                  'content-filter-city',
                  l['mct.city'],
                  v.city,
                  () => widget.options.cities(l.lang),
                  (c) => _set(city: c),
                ),
                pick(
                  'content-filter-service',
                  l['mct.service'],
                  v.service,
                  () => widget.options.verticals(l.lang),
                  (c) => _set(service: c),
                ),
                _date(
                  l,
                  'content-filter-from',
                  l['mct.dateFrom'],
                  v.from,
                  (d) => _set(from: d),
                ),
                _date(
                  l,
                  'content-filter-to',
                  l['mct.dateTo'],
                  v.to,
                  (d) => _set(to: d),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.xs),
            CampaignPicker(
              center: widget.center,
              fieldKey: 'content-filter-campaign',
              value: v.campaignId,
              noneLabel: l['mct.anyCampaign'],
              onChanged: (c) => _set(campaignId: c),
            ),
          ],
        ),
      ],
    );
  }
}
