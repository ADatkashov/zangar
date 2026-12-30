import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../../marketing/marketing_center_api.dart';
import '../../../marketing/ops/content_api.dart';
import '../../admins/admin_parts.dart' show inlineButton;
import '../../localization/loc.dart';
import '../marketing_format.dart';
import 'content_links_fields.dart';
import 'ops_form.dart';
import 'ops_widgets.dart';

/// Server filters of the library. Text filters apply on submit.
class ContentFilters extends StatefulWidget {
  const ContentFilters({super.key, required this.center, required this.value, required this.onChanged});
  final MarketingCenterApi center;
  final ContentFilter value;
  final ValueChanged<ContentFilter> onChanged;

  @override
  State<ContentFilters> createState() => _ContentFiltersState();
}

class _ContentFiltersState extends State<ContentFilters> {
  late final _city = TextEditingController(text: widget.value.city);
  late final _service = TextEditingController(text: widget.value.service);

  @override
  void dispose() {
    _city.dispose();
    _service.dispose();
    super.dispose();
  }

  void _set({String? type, String? status, String? campaignId, String? from, String? to}) {
    final v = widget.value;
    widget.onChanged((
      type: type ?? v.type,
      status: status ?? v.status,
      city: _city.text.trim(),
      service: _service.text.trim(),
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
    Widget text(String key, TextEditingController c, String label) => SizedBox(
      width: 220,
      child: TextField(
        key: Key(key),
        controller: c,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _set(),
        decoration: InputDecoration(isDense: true, labelText: label),
      ),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      OpsChips(
        prefix: 'content-status',
        values: {'': l['mo.all'], for (final s in contentStatuses) s: codeLabel(l, 'mct.status', s)},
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
            values: {'': l['mct.allTypes'], for (final t in contentTypes) t: codeLabel(l, 'mct.type', t)},
            selected: v.type,
            onSelected: (t) => _set(type: t),
          ),
          const SizedBox(height: ZSpace.sm),
          Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            text('content-filter-city', _city, l['mct.city']),
            text('content-filter-service', _service, l['mct.service']),
            TextButton(key: const Key('content-filter-apply'), style: inlineButton, onPressed: _set, child: Text(l['mct.apply'])),
            _date(l, 'content-filter-from', l['mct.dateFrom'], v.from, (d) => _set(from: d)),
            _date(l, 'content-filter-to', l['mct.dateTo'], v.to, (d) => _set(to: d)),
          ]),
          const SizedBox(height: ZSpace.xs),
          CampaignPicker(center: widget.center, fieldKey: 'content-filter-campaign', value: v.campaignId, noneLabel: l['mct.anyCampaign'], onChanged: (c) => _set(campaignId: c)),
        ],
      ),
    ]);
  }
}
