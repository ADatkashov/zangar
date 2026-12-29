import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_field.dart';
import 'strings.dart';

import 'service_type_row.dart';
import 'service_wizard_layout.dart';

class ServiceDetailsStep extends StatelessWidget {
  const ServiceDetailsStep({
    super.key,
    required this.title,
    required this.summary,
    required this.master,
    required this.included,
    required this.start,
    required this.end,
    required this.slot,
    required this.categories,
    required this.category,
    required this.invalid,
    required this.onSlot,
    required this.type,
    required this.onType,
    this.cityCard,
  });

  /// Present only when the city of the new service has to be asked.
  final Widget? cityCard;
  final TextEditingController title;
  final TextEditingController summary;
  final TextEditingController master;
  final TextEditingController included;
  final TextEditingController start;
  final TextEditingController end;
  final int slot;
  final List<ServiceCategory> categories;
  final String? category;
  final Set<String> invalid;
  final ValueChanged<int?> onSlot;
  final ServiceType type;
  final ValueChanged<ServiceType> onType;
  static const slotChoices = [15, 30, 45, 60, 90, 120, 180];
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    String? err(String k, String key) => invalid.contains(k) ? s[key] : null;
    final cat = categories.where((c) => c.id == category).firstOrNull;
    Widget card(List<Widget> children) => wizardCard(context, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));
    final duration = DropdownButtonFormField<int>(
      key: const Key('svc-slot'),
      initialValue: slot,
      isExpanded: true,
      decoration: const InputDecoration(isDense: true),
      items: [for (final m in slotChoices) DropdownMenuItem(value: m, child: Text(formatServiceDuration(s, m)))],
      onChanged: (v) => onSlot(v),
    );
    final durationLabel = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.schedule, color: ZangarColors.of(context).primary),
        const SizedBox(width: ZSpace.sm),
        Flexible(child: Text(s['wizDurationApprox'], style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card([
          wizardHeading(context, s['wizMainInfo']),
          LabeledField(
            label: s['wizNameLabel'],
            isRequired: true,
            child: TextField(key: const Key('svc-title'), controller: title, maxLength: 120, decoration: InputDecoration(errorText: err('title', 'svcRequired'))),
          ),
          LabeledField(
            label: s['wizDescLabel'],
            isRequired: true,
            child: TextField(key: const Key('svc-summary'), controller: summary, maxLength: 500, maxLines: 3, decoration: InputDecoration(errorText: err('summary', 'svcRequired'))),
          ),
        ]),
        if (cityCard != null) ...[const SizedBox(height: ZSpace.md), cityCard!],
        const SizedBox(height: ZSpace.md),
        card([
          wizardHeading(context, s['wizParams']),
          LayoutBuilder(
            builder: (context, c) => c.maxWidth >= 330 && MediaQuery.textScalerOf(context).scale(14) <= 16
                ? Row(children: [Expanded(flex: 3, child: durationLabel), const SizedBox(width: ZSpace.sm), Expanded(flex: 2, child: duration)])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [durationLabel, const SizedBox(height: ZSpace.sm), duration]),
          ),
          const Divider(height: ZSpace.lg),
          ServiceTypeRow(type: type, onChanged: onType),
        ]),
        if (cat != null) ...[const SizedBox(height: ZSpace.md), wizardInfo(context, s['wizShownInCategory'].replaceAll('{name}', cat.title(s.lang)))],
        const SizedBox(height: ZSpace.md),
        // Not in the mock, but required by `POST /partner/services`.
        card([
          wizardHeading(context, s['wizExecutor']),
          LabeledField(
            label: s['svcMaster'],
            isRequired: true,
            child: TextField(key: const Key('svc-master'), controller: master, maxLength: 120, decoration: InputDecoration(errorText: err('master', 'svcRequired'))),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LabeledField(
                  label: s['svcFromTime'],
                  child: TextField(key: const Key('svc-start'), controller: start, keyboardType: TextInputType.datetime, decoration: InputDecoration(errorText: err('start', 'svcTimeInvalid'))),
                ),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: LabeledField(
                  label: s['svcToTime'],
                  child: TextField(key: const Key('svc-end'), controller: end, keyboardType: TextInputType.datetime, decoration: InputDecoration(errorText: err('end', 'svcTimeInvalid'))),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          LabeledField(
            label: s['svcIncluded'],
            child: TextField(
              key: const Key('svc-included'),
              controller: included,
              minLines: 2,
              maxLines: 6,
              decoration: InputDecoration(helperText: s['svcIncludedHelp'], errorText: err('included', 'svcIncludedInvalid')),
            ),
          ),
        ]),
      ],
    );
  }
}
