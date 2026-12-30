import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../service_details/strings_details.dart' show ratingLabel, reviewCountLabel;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'beauty_ui.dart';

String distanceText(Strings s, int meters) {
  final km = (meters / 1000).toStringAsFixed(1);
  return s['beKm'].replaceAll('{d}', s.lang == 'en' ? km : km.replaceFirst('.', ','));
}

/// Stars and the count, or an honest "no reviews yet".
class BeautyRating extends StatelessWidget {
  const BeautyRating({super.key, required this.rating, required this.count});
  final double? rating;
  final int count;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    if (rating == null || count == 0) return Text(s['beNoRating'], style: zHomeText(size: u(26), color: c.hint));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.star_rounded, color: refStar, size: u(34)),
      SizedBox(width: u(6)),
      Text(ratingLabel(s.lang, rating!), style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.ink)),
      SizedBox(width: u(8)),
      Flexible(child: Text('(${reviewCountLabel(s.lang, count)})', maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(26), color: c.hint))),
    ]);
  }
}

/// A salon in the catalog and in favourites: photo with the heart, name, rating, place and the lowest price.
class SalonListCard extends StatelessWidget {
  const SalonListCard({super.key, required this.salon, required this.onTap, required this.favorite, required this.onFavorite});
  final SalonCard salon;
  final VoidCallback onTap;
  final bool favorite;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final place = [
      if (salon.address != null && salon.address!.isNotEmpty) salon.address!,
      if (salon.distanceMeters != null) distanceText(s, salon.distanceMeters!),
    ].join(' · ');
    final price = salon.minPrice == null ? null : s['beFrom'].replaceAll('{p}', formatPrice(salon.minPrice!));
    return BeautyCard(
      key: Key('salon-${salon.id}'),
      onTap: onTap,
      padding: EdgeInsets.all(u(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Stack(children: [
          BeautyPhoto(url: salon.photoUrl ?? salon.logoUrl, cacheKey: 'salon-${salon.id}', height: u(250), width: double.infinity),
          Positioned(
            right: 0,
            top: 0,
            child: IconButton(
              key: Key('salon-heart-${salon.id}'),
              tooltip: s['beFav'],
              onPressed: onFavorite,
              icon: Container(
                padding: EdgeInsets.all(u(10)),
                decoration: BoxDecoration(color: c.card.withValues(alpha: 0.92), shape: BoxShape.circle),
                child: Icon(favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: u(38), color: favorite ? ZHomeColors.favorite : c.ink),
              ),
            ),
          ),
        ]),
        SizedBox(height: u(20)),
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: u(16), runSpacing: u(6), children: [
          Text(salon.name, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.2)),
          BeautyRating(rating: salon.rating, count: salon.ratingCount),
        ]),
        if (place.isNotEmpty || price != null) ...[
          SizedBox(height: u(8)),
          Text.rich(TextSpan(style: zHomeText(size: u(27), color: c.hint, height: 1.3), children: [
            if (place.isNotEmpty) TextSpan(text: place),
            if (place.isNotEmpty && price != null) const TextSpan(text: ' · '),
            if (price != null) TextSpan(text: price, style: TextStyle(color: c.price, fontWeight: FontWeight.w800)),
          ])),
        ],
      ]),
    );
  }
}
