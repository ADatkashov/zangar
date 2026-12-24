import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

import 'service_field.dart';
import 'service_wizard_layout.dart';

class ServicePriceStep extends StatelessWidget {
  const ServicePriceStep({super.key, required this.price, required this.invalid});
  final TextEditingController price;
  final Set<String> invalid;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wizardHeading(context, s['wizCostTitle']),
        DecoratedBox(
          decoration: BoxDecoration(
            color: z.primaryContainer,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: z.primary, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(ZSpace.sm + 2),
            child: Row(
              children: [
                Icon(Icons.radio_button_checked, color: z.primary),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Text(
                    s['wizFixedPrice'],
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: ZSpace.md),
        LabeledField(
          label: s['svcPriceLabel'],
          isRequired: true,
          child: TextField(
            key: const Key('svc-price'),
            controller: price,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: s['wizFixedPriceHint'],
              suffixText: '₸',
              errorText: invalid.contains('price') ? s['svcPriceInvalid'] : null,
            ),
          ),
        ),
        const SizedBox(height: ZSpace.md),
        wizardInfo(context, s['wizPriceInfo']),
      ],
    );
  }
}
