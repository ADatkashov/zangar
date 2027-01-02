import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../catalog/catalog_controller.dart';
import '../home/home_controller.dart';
import '../ui/strings.dart';
import '../verticals/direction_closed.dart';
import 'catalog_cards.dart';

/// The catalog list as a sliver: skeletons, services (or the categories), and the paging footer.
/// The owner rebuilds it when [catalog] changes.
class CatalogResults extends StatelessWidget {
  const CatalogResults({super.key, required this.catalog, required this.home, required this.onSelectCategory, required this.onOpenService, this.plain = false});

  /// Service cards without description, rating and heart (the category page).
  final bool plain;

  final CatalogController catalog;

  /// Source of the favourite state shared with Home and the details screen.
  final HomeController? home;
  final ValueChanged<String> onSelectCategory;
  final ValueChanged<String>? onOpenService;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final services = catalog.servicesMode;
    final count = services ? catalog.services.length : catalog.items.length;
    if (isDirectionClosed(catalog.error)) return const SliverToBoxAdapter(child: DirectionClosedCard());
    if (count == 0 && catalog.loading) {
      return SliverList.builder(
        key: const Key('catalog-loading'),
        itemCount: 5,
        itemBuilder: (context, index) => Container(
          height: 112,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusCard)),
        ),
      );
    }
    if (count == 0 && catalog.error == null) {
      return SliverToBoxAdapter(
        child: Center(
          child: Text(s['catalogEmpty'], key: const Key('catalog-empty')),
        ),
      );
    }
    final hasFooter =
        catalog.error != null || catalog.loading || catalog.hasMore;
    return SliverList.builder(
      itemCount: count + (hasFooter ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == count) {
          if (catalog.error != null) {
            return Column(
              key: const Key('catalog-error'),
              children: [
                Text(s['catalogError'], textAlign: TextAlign.center),
                TextButton(onPressed: catalog.retry, child: Text(s['retry'])),
              ],
            );
          }
          if (catalog.loading) return const Center(child: CircularProgressIndicator());
          return Center(
            child: TextButton(
              onPressed: catalog.loadMore,
              child: Text(s['catalogMore']),
            ),
          );
        }
        if (services) {
          final item = catalog.services[index];
          final override = home?.favoriteOverride(item.id);
          final shown = override ?? item.favorite;
          if (override != null && override != item.favorite) {
            // The tap was made elsewhere (details, Home): fold it into the loaded list so it outlives Home's reload.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) catalog.markFavorite(item.id, override);
            });
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: CatalogServiceCard(
              key: Key('service-${item.id}'),
              item: item,
              plain: plain,
              favorite: shown,
              onFavorite: home == null
                  ? null
                  : () => AuthGuard.require(
                        context,
                        reasonKey: 'authGuardFavorite',
                        action: () {
                          home!.toggleFavorite(item.id, current: shown);
                          catalog.markFavorite(item.id, !shown);
                        },
                      ),
              onTap: onOpenService == null ? null : () => onOpenService!(item.id),
            ),
          );
        }
        final item = catalog.items[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: CatalogCategoryCard(
            key: Key('catalog-category-${item.id}'),
            item: item,
            onTap: () => onSelectCategory(item.id),
          ),
        );
      },
    );
  }
}
