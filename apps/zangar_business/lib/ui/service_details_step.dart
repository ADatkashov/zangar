import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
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
  });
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wizardHeading(context, s['wizMainInfo']),
        TextField(
          key: const Key('svc-title'),
          controller: title,
          maxLength: 120,
          decoration: InputDecoration(labelText: s['wizNameLabel'], errorText: err('title', 'svcRequired')),
        ),
        const SizedBox(height: ZSpace.xs),
        TextField(
          key: const Key('svc-summary'),
          controller: summary,
          maxLength: 500,
          maxLines: 4,
          decoration: InputDecoration(labelText: s['wizDescLabel'], errorText: err('summary', 'svcRequired')),
        ),
        const SizedBox(height: ZSpace.md),
        wizardHeading(context, s['wizParams']),
        TextField(
          key: const Key('svc-master'),
          controller: master,
          maxLength: 120,
          decoration: InputDecoration(labelText: s['svcMaster'], errorText: err('master', 'svcRequired')),
        ),
        const SizedBox(height: ZSpace.xs),
        DropdownButtonFormField<int>(
          key: const Key('svc-slot'),
          initialValue: slot,
          isExpanded: true,
          decoration: InputDecoration(labelText: s['wizDuration'], prefixIcon: const Icon(Icons.schedule)),
          items: [for (final m in slotChoices) DropdownMenuItem(value: m, child: Text('$m ${s['svcMinutes']}'))],
          onChanged: (v) => onSlot(v),
        ),
        const SizedBox(height: ZSpace.md),
        ServiceTypeRow(type: type, onChanged: onType),
        const SizedBox(height: ZSpace.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const Key('svc-start'),
                controller: start,
                keyboardType: TextInputType.datetime,
                decoration: InputDecoration(labelText: s['svcFromTime'], errorText: err('start', 'svcTimeInvalid')),
              ),
            ),
            const SizedBox(width: ZSpace.md),
            Expanded(
              child: TextField(
                key: const Key('svc-end'),
                controller: end,
                keyboardType: TextInputType.datetime,
                decoration: InputDecoration(labelText: s['svcToTime'], errorText: err('end', 'svcTimeInvalid')),
              ),
            ),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        TextField(
          key: const Key('svc-included'),
          controller: included,
          minLines: 2,
          maxLines: 6,
          decoration: InputDecoration(
            labelText: s['svcIncluded'],
            helperText: s['svcIncludedHelp'],
            errorText: err('included', 'svcIncludedInvalid'),
          ),
        ),
        if (cat != null) ...[const SizedBox(height: ZSpace.md), wizardInfo(context, '${s['svcCategory']}: ${cat.title(s.lang)}')],
      ],
    );
  }
}
