import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../catalog/catalog_repository.dart' show CatalogService;
import '../service_details/service_details_screen.dart' show openServiceDetails;
import '../shell/scope.dart' show ShellScope;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'search_cards.dart';
import 'search_controller.dart';

String _priceOf(Strings s, CatalogService item) => switch (item.priceType) {
      'fixed' => formatPrice(item.priceFromTenge),
      'negotiable' => s['detailsPriceNegotiable'],
      'after_diagnostics' => s['detailsPriceDiagnostics'],
      _ => '${s['priceFrom']} ${formatPrice(item.priceFromTenge)}',
    };

/// «Найдено 12 услуг» for the services tab (plural forms live in the strings table); other tabs keep the generic label.
/// A service in the search results.
class SearchServiceCard extends StatelessWidget {
  const SearchServiceCard({super.key, required this.item, required this.ctl, required this.onOpen});
  final VoidCallback onOpen;
  final CatalogService item;
  final CatalogSearchController ctl;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final radius = BorderRadius.circular(u(36));
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.cardBorder)),
      child: InkWell(
        borderRadius: radius,
        onTap: () {
          onOpen();
          openServiceDetails(context, item.id, city: ShellScope.of(context).home.citySlug);
        },
        child: Padding(
          padding: EdgeInsets.all(u(20)),
          child: Row(children: [
            SizedBox(width: u(180), height: u(180), child: ClipRRect(borderRadius: BorderRadius.circular(u(28)), child: searchImage(item.imageUrl, item.imageCacheKey, u, c))),
            SizedBox(width: u(24)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.15)),
                if (item.description.isNotEmpty) ...[
                  SizedBox(height: u(6)),
                  Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), color: c.hint, height: 1.25)),
                ],
                SizedBox(height: u(10)),
                Row(children: [
                  if (item.rating != null) ...[
                    Icon(Icons.star_rounded, color: refStar, size: u(34)),
                    SizedBox(width: u(6)),
                    Flexible(child: Text(searchRating(s, item.rating, item.reviewCount), maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink))),
                    SizedBox(width: u(20)),
                  ],
                  Icon(Icons.work_outline_rounded, color: c.hint, size: u(34)),
                  SizedBox(width: u(6)),
                  Flexible(child: Text(_priceOf(s, item), maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: FontWeight.w600, color: c.ink))),
                ]),
              ]),
            ),
            Semantics(checked: item.favorite, button: true, label: s['homeFavorite'], onTap: () => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () { ZHaptics.selection(); ctl.toggleFavorite(item.id); }), excludeSemantics: true, child: IconButton(
              key: Key('search-favorite-${item.id}'),
              tooltip: s['homeFavorite'],
              onPressed: () => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () { ZHaptics.selection(); ctl.toggleFavorite(item.id); }),
              icon: Icon(item.favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: item.favorite ? const Color(0xFFE5393B) : c.accent, size: u(52)),
            )),
          ]),
        ),
      ),
    );
  }
}
