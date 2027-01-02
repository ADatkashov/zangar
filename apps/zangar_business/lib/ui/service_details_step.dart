import 'package:material_ui/material_ui.dart';

import 'service_v31.dart';
import 'service_wizard_layout.dart';
import 'strings.dart';

/// Step 2 (BZ-V3-093): name, description, what is included and the add-ons. The master name is not on
/// the frame, but `POST /partner/services` requires it, so it follows them.
class ServiceDetailsStep extends StatelessWidget {
  const ServiceDetailsStep({
    super.key,
    required this.title,
    required this.summary,
    required this.master,
    required this.included,
    required this.invalid,
    required this.addons,
  });

  final TextEditingController title;
  final TextEditingController summary;
  final TextEditingController master;
  final TextEditingController included;
  final Set<String> invalid;
  final Widget addons;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    String? err(String k, String key) => invalid.contains(k) ? s[key] : null;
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
            decoration: InputDecoration(errorText: err('included', 'svcIncludedInvalid')),
          ),
        ),
        addons,
        const SizedBox(height: 16),
        ServiceField(
          label: s['svcMaster'],
          child: TextField(key: const Key('svc-master'), controller: master, maxLength: 120, decoration: InputDecoration(counterText: '', errorText: err('master', 'svcRequired'))),
        ),
      ],
    );
  }
}
