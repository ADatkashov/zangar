import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import 'people_v31.dart';
import 'strings.dart';
import 'v2_list.dart';

/// The services list of Control Design V2: one card per service with its price, company, category, publication state
/// and the featured and publish controls.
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
    required this.footer,
  });

  /// The last line of the list.
  final Widget footer;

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
    return ListView.separated(
      key: const Key('cat-services-list'),
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.sm),
      itemBuilder: (context, i) {
        if (i == items.length) return footer;
        final c = items[i];
        final cat = categoryTitle(c.categoryId);
        final controls = [
          PTag(tone: c.active ? PTone.success : PTone.neutral, label: c.active ? s['catStPublished'] : s['catStHidden']),
          featuredButton(c),
          if (canPublish) Switch(key: Key('service-switch-${c.id}'), value: c.active, onChanged: busy.contains(c.id) ? null : (_) => onToggleActive(c)),
        ];
        final facts = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(c.title, style: t.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
            Text(
              '${s['catFrom']} ${price(c.priceFrom)} ₸ · ${c.partnerName} · ${cityName(c.city)}',
              style: t.bodySmall?.copyWith(color: z.muted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (cat != null)
              Text(
                cat,
                key: Key('service-category-${c.id}'),
                style: t.bodySmall?.copyWith(color: z.primary),
              ),
          ],
        );
        return ZCard(
          key: Key('service-${c.id}'),
          onTap: () => onOpen(c),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final wide = bounds.maxWidth >= 560 && MediaQuery.textScalerOf(context).scale(16) <= 20;
              final head = Row(
                children: [
                  const IconTile(icon: Icons.handyman_outlined),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: facts),
                  if (wide) ...controls,
                ],
              );
              if (wide) return head;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  head,
                  Row(
                    children: [
                      Expanded(
                        child: Align(alignment: Alignment.centerLeft, child: controls.first),
                      ),
                      ...controls.skip(1),
                    ],
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

/// A phone row of frame 9615:422230: title, price with company and city, publication state. The publish and featured
/// switches are in the editor the row opens.
class CatalogServiceRow extends StatelessWidget {
  const CatalogServiceRow({super.key, required this.service, required this.under, required this.status, required this.onTap});
  final CatalogService service;
  final String under;
  final String status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 74),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(service.title, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                    Text(under, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  ],
                ),
              ),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 140), child: Text(status, textAlign: TextAlign.end, style: ZV31Text.bodyStrong.copyWith(color: z.ink))),
            ],
          ),
        ),
      ),
    );
  }
}
