import 'package:material_ui/material_ui.dart';

import '../services/services_api.dart';
import 'service_type_row.dart';
import 'service_v31.dart';
import 'service_wizard_layout.dart';
import 'strings.dart';

/// Step 2 (BZ-V3-093): name, description, what is included and the add-ons. The master name (required
/// by `POST /partner/services`) and the service type are not on the frame and follow the three fields.
class ServiceDetailsStep extends StatelessWidget {
  const ServiceDetailsStep({
    super.key,
    required this.title,
    required this.summary,
    required this.master,
    required this.included,
    required this.categories,
    required this.category,
    required this.invalid,
    required this.type,
    required this.onType,
    required this.addons,
  });

  final TextEditingController title;
  final TextEditingController summary;
  final TextEditingController master;
  final TextEditingController included;
  final List<ServiceCategory> categories;
  final String? category;
  final Set<String> invalid;
  final ServiceType type;
  final ValueChanged<ServiceType> onType;
  final Widget addons;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    String? err(String k, String key) => invalid.contains(k) ? s[key] : null;
    final cat = categories.where((c) => c.id == category).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wizardHeading(context, s['wizMainInfo']),
        ServiceField(
          label: s['svcNameShort'],
          child: TextField(key: const Key('svc-title'), controller: title, maxLength: 120, decoration: InputDecoration(counterText: '', errorText: err('title', 'svcRequired'))),
        ),
        ServiceField(
          label: s['svcDescShort'],
          child: TextField(key: const Key('svc-summary'), controller: summary, maxLength: 500, minLines: 1, maxLines: 5, decoration: InputDecoration(counterText: '', errorText: err('summary', 'svcRequired'))),
        ),
        ServiceField(
          label: s['svcIncluded'],
          child: TextField(
            key: const Key('svc-included'),
            controller: included,
            minLines: 1,
            maxLines: 6,
            decoration: InputDecoration(helperText: s['svcIncludedHelp'], helperMaxLines: 2, errorText: err('included', 'svcIncludedInvalid')),
          ),
        ),
        addons,
        const SizedBox(height: 16),
        ServiceField(
          label: s['svcMaster'],
          child: TextField(key: const Key('svc-master'), controller: master, maxLength: 120, decoration: InputDecoration(counterText: '', errorText: err('master', 'svcRequired'))),
        ),
        ServiceTypeRow(type: type, onChanged: onType),
        const SizedBox(height: 12),
        if (cat != null) wizardInfo(context, s['wizShownInCategory'].replaceAll('{name}', cat.title(s.lang))),
      ],
    );
  }
}
