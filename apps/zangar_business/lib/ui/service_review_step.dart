import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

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
    required this.summary,
    required this.price,
    required this.slot,
    required this.start,
    required this.end,
    required this.master,
    required this.photos,
    required this.onEdit,
    required this.type,
    required this.visitFee,
    required this.addons,
    this.city,
  });

  /// Name of the city picked in the wizard; null when the company city is used.
  final String? city;
  final List<ServiceCategory> categories;
  final String? category;
  final String title;
  final String summary;
  final String price;
  final int slot;
  final String start;
  final String end;
  final String master;
  final List<PickedServicePhoto> photos;
  final ValueChanged<int> onEdit;
  final ServiceType type;
  final int visitFee;
  final List<ServiceAddon> addons;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final cat = categories.where((c) => c.id == category).firstOrNull;
    // (key, label, value, the step that edits it)
    final rows = <(String, String, String, int)>[
      ('category', s['wizSCategory'], cat?.title(s.lang) ?? s['wizNone'], 0),
      ('title', s['svcNameShort'], title.trim(), 1),
      ('summary', s['svcDescShort'], summary.trim(), 1),
      ('price', s['svcPriceShort'], '${s['svcFrom']} ${formatPrice(int.tryParse(price.trim()) ?? 0)}', 2),
      ('slot', s['svcDurationShort'], '$slot ${s['svcMinutes']}', 2),
      ('hours', s['wizWorkHours'], '${start.trim()}–${end.trim()}', 2),
      if (city != null) ('city', s['svcCityLabel'], city!, 2),
      ('master', s['svcMaster'], master.trim(), 1),
      ('type', s['svcType'], s[switch (type) { ServiceType.home => 'svcTypeHomeVisit', ServiceType.office => 'svcTypeOffice', ServiceType.both => 'svcTypeBoth' }], 1),
      if (visitFee > 0) ('visit', s['svcVisit'], '+${formatPrice(visitFee)}', 2),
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
              child: Row(
                key: Key('wiz-review-$key'),
                children: [
                  Expanded(child: ServiceFactRow(label: label, value: value.isEmpty ? s['wizNone'] : value)),
                  const SizedBox(width: 4),
                  ZV31Icon(ZV31Glyph.chevronRight, size: 16, color: z.inkMuted),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        wizardInfo(context, s['wizAfterPublish']),
      ],
    );
  }
}
