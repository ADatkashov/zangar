import 'package:material_ui/material_ui.dart';

import '../services/services_api.dart';
import 'service_photos.dart';
import 'price_format.dart' show formatPrice;
import 'strings.dart';

import 'service_v31.dart';
import 'service_wizard_layout.dart';

class ServiceReviewStep extends StatelessWidget {
  const ServiceReviewStep({
    super.key,
    required this.categories,
    required this.category,
    required this.title,
    required this.price,
    required this.fixed,
    required this.slot,
    required this.photos,
    required this.onEdit,
    required this.addons,
    this.city,
  });

  /// Name of the city picked in the wizard; null when the company city is used.
  final String? city;
  final List<ServiceCategory> categories;
  final String? category;
  final String title;
  final String price;
  final bool fixed;
  final int slot;
  final List<PickedServicePhoto> photos;
  final ValueChanged<int> onEdit;
  final List<ServiceAddon> addons;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final cat = categories.where((c) => c.id == category).firstOrNull;
    // (key, label, value, the step that edits it)
    final rows = <(String, String, String, int)>[
      ('category', s['wizSCategory'], cat?.title(s.lang) ?? s['wizNone'], 0),
      ('title', s['svcNameShort'], title.trim(), 1),
      ('price', s['svcPriceShort'], '${fixed ? '' : '${s['svcFrom']} '}${formatPrice(int.tryParse(price.trim()) ?? 0)}', 2),
      ('slot', s['svcDurationShort'], '$slot ${s['svcMinutes']}', 2),
      if (city != null) ('city', s['svcCityLabel'], city!, 2),
      ('extras', s['svcAddonsTitle'], '${addons.length}', 1),
      ('photos', s['svcPhotosCountLabel'], '${photos.length}', 3),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wizardHeading(context, s['wizReviewTitle']),
        for (final (key, label, value, step) in rows)
          Semantics(
            button: true,
            hint: s['wizEditRow'],
            child: InkWell(
              key: Key('wiz-edit-$key'),
              onTap: () => onEdit(step),
              child: KeyedSubtree(
                key: Key('wiz-review-$key'),
                child: ServiceFactRow(label: label, value: value.isEmpty ? s['wizNone'] : value),
              ),
            ),
          ),
      ],
    );
  }
}
