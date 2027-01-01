import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_repository.dart';
import '../home/v31_widgets.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;

Widget? _photo(String? url, String? cacheKey) => url == null
    ? null
    : CachedNetworkImage(imageUrl: url, cacheKey: cacheKey, fit: BoxFit.cover, placeholder: (_, _) => const SizedBox.shrink(), errorWidget: (_, _, _) => const SizedBox.shrink());

class CatalogServiceCard extends StatelessWidget {
  const CatalogServiceCard({super.key, required this.item, required this.favorite, required this.onFavorite, required this.onTap, this.plain = false});

  /// The category page (127:103233) draws only the picture, the title and the price.
  final bool plain;

  final CatalogService item;
  final bool favorite;
  final VoidCallback? onFavorite;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        final s = Strings.of(context);
        final price = switch (item.priceType) {
          'fixed' => formatPrice(item.priceFromTenge),
          'negotiable' => s['detailsPriceNegotiable'],
          'after_diagnostics' => s['detailsPriceDiagnostics'],
          _ => s['priceFrom'].replaceAll('{p}', formatPrice(item.priceFromTenge)),
        };
        return V31ItemCard(
          thumb: V31Thumb(image: _photo(item.imageUrl, item.imageCacheKey)),
          title: item.title,
          meta: plain || item.description.isEmpty ? null : item.description,
          extra: plain || item.rating == null ? null : _Rating(rating: item.rating, reviewCount: item.reviewCount),
          price: Text(price, key: Key('catalog-price-${item.id}'), style: ZV31Text.bodyStrong.copyWith(color: z.primary)),
          trailing: plain ? null : V31Heart(key: Key('catalog-favorite-${item.id}'), disc: false, favorite: favorite, label: s['homeFavorite'], onTap: onFavorite),
          onTap: onTap,
        );
      });
}

class CatalogCategoryCard extends StatelessWidget {
  const CatalogCategoryCard({super.key, required this.item, required this.onTap});

  final CatalogCategory item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        return V31ItemCard(
          thumb: V31Thumb(image: _photo(item.imageUrl, item.imageCacheKey), fallback: ZCategoryIcon(iconKey: item.icon, size: 36, color: z.primary)),
          title: item.title,
          meta: item.description.isEmpty ? null : item.description,
          extra: _Rating(rating: item.rating, reviewCount: item.reviewCount),
          trailing: ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
          onTap: onTap,
        );
      });
}

class _Rating extends StatelessWidget {
  const _Rating({required this.rating, required this.reviewCount});

  final double? rating;
  final int reviewCount;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final value = rating?.toStringAsFixed(1);
    if (value == null) return Text(s['catalogNoReviews'], style: ZV31Text.caption.copyWith(color: z.inkMuted));
    return V31Rating(value: s.lang == 'en' ? value : value.replaceAll('.', ','), count: '(${MaterialLocalizations.of(context).formatDecimal(reviewCount)})');
  }
}
