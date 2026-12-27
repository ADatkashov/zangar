import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import 'strings.dart';
import 'control_palette.dart';

/// Compact (phone) rendering of the services list: one card per service with the
/// category pill, price, status and the featured/publish controls (ref-106 columns).
class CatalogServiceCards extends StatelessWidget {
  const CatalogServiceCards({
    super.key,
    required this.items,
    required this.categoryTitle,
    required this.price,
    required this.busy,
    required this.cityName,
    required this.canPublish,
    required this.onOpen,
    required this.onToggleActive,
    required this.featuredButton,
  });

  final List<CatalogService> items;
  final String? Function(String? categoryId) categoryTitle;
  final String Function(int value) price;
  final Set<String> busy;
  final String Function(String slug) cityName;

  /// Publishing needs CATALOG_WRITE; without it the switch is not offered.
  final bool canPublish;
  final void Function(CatalogService) onOpen;
  final void Function(CatalogService) onToggleActive;
  final Widget Function(CatalogService) featuredButton;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    const violet = controlViolet;
    return ListView.separated(
      key: const Key('cat-services-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final c = items[i];
        final cat = categoryTitle(c.categoryId);
        return ZCard(
          key: Key('service-${c.id}'),
          onTap: () => onOpen(c),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: violet.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.handyman_outlined,
                      size: 21,
                      color: violet,
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.title,
                          style: t.titleSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${c.partnerName} · ${cityName(c.city)}',
                          style: t.bodySmall?.copyWith(color: z.muted),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: ZSpace.xs),
                        Wrap(
                          spacing: ZSpace.sm,
                          runSpacing: ZSpace.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (cat != null)
                              Container(
                                key: Key('service-category-${c.id}'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: violet.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  cat,
                                  style: t.bodySmall?.copyWith(
                                    color: violet,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            Text(
                              '${s['catFrom']} ${price(c.priceFrom)} ₸',
                              style: t.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: c.active
                            ? ZStatusKind.success
                            : ZStatusKind.declined,
                        label: c.active
                            ? s['catStPublished']
                            : s['catStHidden'],
                      ),
                    ),
                  ),
                  featuredButton(c),
                  if (canPublish)
                    Switch(
                      key: Key('service-switch-${c.id}'),
                      value: c.active,
                      onChanged: busy.contains(c.id)
                          ? null
                          : (_) => onToggleActive(c),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
