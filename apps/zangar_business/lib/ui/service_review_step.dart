import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'service_photos.dart';
import 'price_format.dart' show formatPrice;
import 'strings.dart';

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
    final z = ZangarColors.of(context);
    final cat = categories.where((c) => c.id == category).firstOrNull;
    final rows = <(String, IconData, String, String, int)>[
      ('category', Icons.layers_outlined, s['wizSCategory'], cat?.title(s.lang) ?? s['wizNone'], 0),
      ('title', Icons.work_outline, s['wizNameLabel'], title.trim(), 1),
      ('summary', Icons.description_outlined, s['svcDescriptionLabel'], summary.trim(), 1),
      ('price', Icons.payments_outlined, s['wizSPrice'], '${s['svcFrom']} ${formatPrice(int.tryParse(price.trim()) ?? 0)}', 2),
      ('slot', Icons.schedule, s['wizDuration'], formatServiceDuration(s, slot), 1),
      ('hours', Icons.access_time, s['wizWorkHours'], '${start.trim()}–${end.trim()}', 1),
      ('master', Icons.person_outline, s['svcMaster'], master.trim(), 1),
      if (city != null) ('city', Icons.location_city_outlined, s['companyCity'], city!, 1),
      ('type', Icons.location_on_outlined, s['svcType'], s[switch (type) { ServiceType.home => 'svcTypeHomeVisit', ServiceType.office => 'svcTypeOffice', ServiceType.both => 'svcTypeBoth' }], 1),
      (
        'extras',
        Icons.add_circle_outline,
        s['svcExtras'],
        [
          if (visitFee > 0) '${s['svcVisit']} +${formatPrice(visitFee)}',
          for (final a in addons) '${a.title} +${formatPrice(a.price)}',
        ].join('\n'),
        2,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        wizardHeading(context, s['wizReviewTitle']),
        Text(s['wizReviewLead'], style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: z.muted)),
        const SizedBox(height: ZSpace.md),
        wizardCard(
          context,
          Column(
            children: [
              for (final (key, icon, label, value, step) in rows)
                Container(
                  key: Key('wiz-review-$key'),
                  margin: const EdgeInsets.only(bottom: ZSpace.xs + 2),
                  padding: const EdgeInsets.fromLTRB(ZSpace.sm + 2, ZSpace.xs, ZSpace.xs, ZSpace.xs),
                  decoration: BoxDecoration(border: Border.all(color: z.outline), borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: z.primary, size: 22),
                      const SizedBox(width: ZSpace.sm + 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                            Text(value.isEmpty ? s['wizNone'] : value, style: Theme.of(context).textTheme.bodyMedium),
                          ],
                        ),
                      ),
                      IconButton(
                        key: Key('wiz-edit-$key'),
                        tooltip: s['wizEditRow'],
                        visualDensity: VisualDensity.compact,
                        onPressed: () => onEdit(step),
                        icon: Icon(Icons.edit_outlined, color: z.primary, size: 22),
                      ),
                    ],
                  ),
                ),
              Container(
                key: const Key('wiz-review-photos'),
                padding: const EdgeInsets.fromLTRB(ZSpace.sm + 2, ZSpace.xs, ZSpace.xs, ZSpace.xs),
                decoration: BoxDecoration(border: Border.all(color: z.outline), borderRadius: BorderRadius.circular(14)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.image_outlined, color: z.primary, size: 22),
                    const SizedBox(width: ZSpace.sm + 2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s['wizPhotosCount'].replaceAll('{n}', '${photos.length}'),
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (photos.isNotEmpty) ...[
                            const SizedBox(height: ZSpace.xs),
                            Wrap(
                              spacing: ZSpace.xs,
                              runSpacing: ZSpace.xs,
                              children: [
                                for (final p in photos.take(4))
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.memory(
                                      p.bytes,
                                      width: 56,
                                      height: 56,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const SizedBox(width: 56, height: 56),
                                    ),
                                  ),
                              ],
                            ),
                          ] else
                            Text(s['wizNone'], style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('wiz-edit-photos'),
                      tooltip: s['wizEditRow'],
                      visualDensity: VisualDensity.compact,
                      onPressed: () => onEdit(3),
                      icon: Icon(Icons.edit_outlined, color: z.primary, size: 22),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ZSpace.md),
        wizardInfo(context, s['wizAfterPublish']),
      ],
    );
  }
}
