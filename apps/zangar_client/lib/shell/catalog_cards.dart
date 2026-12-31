import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_repository.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;

class CatalogServiceCard extends StatelessWidget {
  Widget _price(BuildContext context, String price) {
    final u = context.hpx;
    return Text(
      price,
      key: Key('catalog-price-${item.id}'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: zHomeText(
        size: u(22),
        weight: FontWeight.w800,
        color: ZHomeColors.of(context).accent,
      ),
    );
  }

  const CatalogServiceCard({
    super.key,
    required this.item,
    required this.favorite,
    required this.onFavorite,
    required this.onTap,
  });

  final CatalogService item;
  final bool favorite;
  final VoidCallback? onFavorite;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final s = Strings.of(context);
    final radius = BorderRadius.circular(u(21));
    final url = item.imageUrl;
    final placeholder = ColoredBox(
      color: colors.tile,
      child: Center(
        child: Icon(Icons.home_repair_service_rounded, size: u(47), color: colors.icon),
      ),
    );
    final price = switch (item.priceType) {
      'fixed' => formatPrice(item.priceFromTenge),
      'negotiable' => s['detailsPriceNegotiable'],
      'after_diagnostics' => s['detailsPriceDiagnostics'],
      _ => s['priceFrom'].replaceAll('{p}', formatPrice(item.priceFromTenge)),
    };
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.cardBorder),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(u(5)),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: u(192),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(u(17)),
                    child: url == null
                        ? placeholder
                        : CachedNetworkImage(
                            imageUrl: url,
                            cacheKey: item.imageCacheKey,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => placeholder,
                            errorWidget: (_, _, _) => placeholder,
                          ),
                  ),
                ),
                SizedBox(width: u(18)),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: u(7)),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: zHomeText(
                            size: u(24),
                            weight: FontWeight.w800,
                            height: 1.12,
                            color: colors.ink,
                          ),
                        ),
                        if (item.description.isNotEmpty) ...[
                          SizedBox(height: u(3)),
                          Text(
                            item.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: zHomeText(
                              size: u(18),
                              height: 1.17,
                              color: colors.ink,
                            ),
                          ),
                        ],
                        SizedBox(height: u(7)),
                        item.rating == null
                            ? Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: u(27),
                                    color: colors.accent,
                                  ),
                                  SizedBox(width: u(10)),
                                  Flexible(child: _price(context, price)),
                                ],
                              )
                            : Row(
                                children: [
                                  Flexible(
                                    child: _Rating(
                                      rating: item.rating,
                                      reviewCount: item.reviewCount,
                                    ),
                                  ),
                                  const Spacer(),
                                  Flexible(child: _price(context, price)),
                                ],
                              ),
                      ],
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.topRight,
                  child: Semantics(checked: favorite, button: true, label: s['homeFavorite'], onTap: onFavorite, excludeSemantics: true, child: IconButton(
                    key: Key('catalog-favorite-${item.id}'),
                    tooltip: s['homeFavorite'],
                    onPressed: onFavorite,
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      favorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: favorite ? const Color(0xFFE5393B) : colors.accent,
                      size: u(32),
                    ),
                  )),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CatalogCategoryCard extends StatelessWidget {
  const CatalogCategoryCard({super.key, required this.item, required this.onTap});

  final CatalogCategory item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final radius = BorderRadius.circular(u(21));
    final url = item.imageUrl;
    final placeholder = ColoredBox(
      color: colors.tile,
      child: Center(
        child: ZCategoryIcon(
          iconKey: item.icon,
          size: u(47),
          color: colors.icon,
        ),
      ),
    );
    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.cardBorder),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(u(5)),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: u(192),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(u(17)),
                    child: url == null
                        ? placeholder
                        : CachedNetworkImage(
                            imageUrl: url,
                            cacheKey: item.imageCacheKey,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => placeholder,
                            errorWidget: (_, _, _) => placeholder,
                          ),
                  ),
                ),
                SizedBox(width: u(22)),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: u(7)),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: zHomeText(
                            size: u(24),
                            weight: FontWeight.w800,
                            height: 1.12,
                            color: colors.ink,
                          ),
                        ),
                        if (item.description.isNotEmpty) ...[
                          SizedBox(height: u(3)),
                          Text(
                            item.description,
                            style: zHomeText(
                              size: u(18),
                              height: 1.17,
                              color: colors.ink,
                            ),
                          ),
                        ],
                        SizedBox(height: u(7)),
                        _Rating(rating: item.rating, reviewCount: item.reviewCount),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: u(6)),
                Center(
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: u(29),
                    color: colors.ink,
                  ),
                ),
                SizedBox(width: u(5)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Rating extends StatelessWidget {
  const _Rating({required this.rating, required this.reviewCount});

  final double? rating;
  final int reviewCount;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    final colors = ZHomeColors.of(context);
    final s = Strings.of(context);
    final value = rating?.toStringAsFixed(1);
    final style = zHomeText(size: u(18), color: colors.ink, height: 1.15);
    if (value == null) {
      return Text(
        s['catalogNoReviews'],
        style: style.copyWith(color: colors.hint),
      );
    }
    return Wrap(
      spacing: u(5),
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(Icons.star_rounded, color: const Color(0xFFFFB900), size: u(25)),
        Text(
          s.lang == 'en' ? value : value.replaceAll('.', ','),
          style: zHomeText(
            size: u(19),
            weight: FontWeight.w800,
            color: colors.ink,
          ),
        ),
        Text(
          '(${MaterialLocalizations.of(context).formatDecimal(reviewCount)})',
          style: style,
        ),
      ],
    );
  }
}
