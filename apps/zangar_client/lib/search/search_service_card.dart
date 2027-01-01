import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../catalog/catalog_repository.dart' show CatalogService;
import '../service_details/service_details_screen.dart' show openServiceDetails;
import '../shell/scope.dart' show ShellScope;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import '../home/v31_widgets.dart';
import 'search_cards.dart';
import 'search_controller.dart';

String _priceOf(Strings s, CatalogService item) => switch (item.priceType) {
      'fixed' => formatPrice(item.priceFromTenge),
      'negotiable' => s['detailsPriceNegotiable'],
      'after_diagnostics' => s['detailsPriceDiagnostics'],
      _ => s['priceFrom'].replaceAll('{p}', formatPrice(item.priceFromTenge)),
    };

/// A service in the search results.
class SearchServiceCard extends StatelessWidget {
  const SearchServiceCard({super.key, required this.item, required this.ctl, required this.onOpen});
  final VoidCallback onOpen;
  final CatalogService item;
  final CatalogSearchController ctl;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        void toggle() => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () {
              ZHaptics.selection();
              ctl.toggleFavorite(item.id);
            });
        return V31ItemCard(
          thumb: V31Thumb(image: searchImage(item.imageUrl, item.imageCacheKey)),
          title: item.title,
          meta: item.description.isEmpty ? null : item.description,
          extra: item.rating == null ? null : V31Rating(value: searchRating(s, item.rating, item.reviewCount)),
          price: Text(_priceOf(s, item), style: ZV31Text.bodyStrong.copyWith(color: z.primary)),
          trailing: V31Heart(key: Key('search-favorite-${item.id}'), disc: false, favorite: item.favorite, label: s['homeFavorite'], onTap: toggle),
          onTap: () {
            onOpen();
            openServiceDetails(context, item.id, city: ShellScope.of(context).home.citySlug);
          },
        );
      });
}
