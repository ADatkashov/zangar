import 'package:material_ui/material_ui.dart';

import 'service_v31.dart';
import 'v31_company_kit.dart';
import 'service_wizard_layout.dart';
import 'strings.dart';

/// Step 3 (BZ-V3-094, 106): «от» or fixed price, visit duration, working hours and the city.
class ServicePriceStep extends StatelessWidget {
  const ServicePriceStep({
    super.key,
    required this.price,
    required this.start,
    required this.end,
    required this.slot,
    required this.onSlot,
    required this.invalid,
    required this.city,
    required this.fixed,
    required this.onFixed,
  });
  final TextEditingController price;
  final TextEditingController start;
  final TextEditingController end;
  final int slot;
  final ValueChanged<int> onSlot;
  final Set<String> invalid;
  final Widget city;
  final bool fixed;
  final ValueChanged<bool> onFixed;

  static const slotChoices = [15, 30, 45, 60, 90, 120, 180];

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    Widget time(String key, String label, TextEditingController controller, String field) => ServiceField(
      label: label,
      child: TextField(
        key: Key(key),
        controller: controller,
        keyboardType: TextInputType.datetime,
        decoration: InputDecoration(errorText: invalid.contains(field) ? s['svcTimeInvalid'] : null, errorMaxLines: 2),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wizardHeading(context, s['wizPriceTitle']),
        V31Segments(
          labels: [s['wizPriceFrom'], s['wizPriceFixed']],
          keys: const [Key('svc-price-from'), Key('svc-price-fixed')],
          selected: fixed ? 1 : 0,
          onSelected: (i) => onFixed(i == 1),
        ),
        const SizedBox(height: 12),
        ServiceField(
          label: s['svcPriceTenge'],
          child: TextField(
            key: const Key('svc-price'),
            controller: price,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(errorText: invalid.contains('price') ? s['svcPriceInvalid'] : null),
          ),
        ),
        ServiceField(
          label: s['svcDurationMin'],
          child: DropdownButtonFormField<int>(
            key: const Key('svc-slot'),
            initialValue: slot,
            isExpanded: true,
            items: [for (final m in slotChoices) DropdownMenuItem(value: m, child: Text('$m'))],
            onChanged: (v) => onSlot(v ?? slot),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: time('svc-start', s['svcHoursFrom'], start, 'start')),
            const SizedBox(width: 12),
            Expanded(child: time('svc-end', s['svcHoursTo'], end, 'end')),
          ],
        ),
        city,
      ],
    );
  }
}
