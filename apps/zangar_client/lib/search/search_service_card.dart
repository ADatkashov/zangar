import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_repository.dart' show CatalogService;
import '../service_details/service_details_screen.dart' show openServiceDetails;
import '../shell/scope.dart' show ShellScope;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import '../home/v31_widgets.dart';
import 'search_cards.dart';

String _priceOf(Strings s, CatalogService item) => switch (item.priceType) {
      'fixed' => formatPrice(item.priceFromTenge),
      'negotiable' => s['detailsPriceNegotiable'].toLowerCase(),
      'after_diagnostics' => s['detailsPriceDiagnostics'].toLowerCase(),
      _ => s['priceFrom'].replaceAll('{p}', formatPrice(item.priceFromTenge)),
    };

/// A service in the search results: picture, title, its category and the price. Saving it is on its details screen.
class SearchServiceCard extends StatelessWidget {
  const SearchServiceCard({super.key, required this.item, required this.onOpen});
  final VoidCallback onOpen;
  final CatalogService item;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final s = Strings.of(context);
        final z = ZV31.of(context);
        final home = ShellScope.of(context).home;
        // The results name a category only by id; its title comes with the Home answer.
        final category = home.data?.categories.where((c) => c.id == item.categoryId).firstOrNull?.title;
        return V31ItemCard(
          thumb: V31Thumb(size: 96, image: searchImage(item.imageUrl, item.imageCacheKey)),
          title: item.title,
          meta: category,
          extra: item.rating == null ? null : V31Rating(value: searchRating(s, item.rating, item.reviewCount)),
          price: Text(_priceOf(s, item), style: ZV31Text.bodyStrong.copyWith(color: z.primary)),
          onTap: () {
            onOpen();
            openServiceDetails(context, item.id, city: home.citySlug);
          },
        );
      });
}
