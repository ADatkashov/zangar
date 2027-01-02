import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../service_details/strings_details.dart' show ratingLabel, reviewCountLabel;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'beauty_ui.dart';

String distanceText(Strings s, int meters) {
  final km = (meters / 1000).toStringAsFixed(1);
  return s['beKm'].replaceAll('{d}', s.lang == 'en' ? km : km.replaceFirst('.', ','));
}

/// The star and the count, or an honest "no reviews yet".
class BeautyRating extends StatelessWidget {
  const BeautyRating({super.key, required this.rating, required this.count});
  final double? rating;
  final int count;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    if (rating == null || count == 0) return Text(s['beNoRating'], style: muted);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.star_rounded, color: z.accent, size: 16),
      const SizedBox(width: 4),
      Text(ratingLabel(s.lang, rating!), style: ZV31Text.captionStrong.copyWith(color: z.ink)),
      const SizedBox(width: 6),
      Flexible(child: Text('(${reviewCountLabel(s.lang, count)})', maxLines: 1, overflow: TextOverflow.ellipsis, style: muted)),
    ]);
  }
}

/// A salon in the catalog and in favourites: thumbnail, name, rating, place, the lowest price and the heart.
class SalonListCard extends StatelessWidget {
  const SalonListCard({super.key, required this.salon, required this.onTap, required this.favorite, required this.onFavorite});
  final SalonCard salon;
  final VoidCallback onTap;
  final bool favorite;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final place = [
      if (salon.address != null && salon.address!.isNotEmpty) salon.address!,
      if (salon.distanceMeters != null) distanceText(s, salon.distanceMeters!),
    ].join(' · ');
    final price = salon.minPrice == null ? null : s['beFrom'].replaceAll('{p}', formatPrice(salon.minPrice!));
    return BeautyCard(
      key: Key('salon-${salon.id}'),
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        BeautyPhoto(url: salon.photoUrl ?? salon.logoUrl, cacheKey: 'salon-${salon.id}', width: 72, height: 72),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
            Text(salon.name, style: ZV31Text.subtitle.copyWith(color: z.ink)),
            BeautyRating(rating: salon.rating, count: salon.ratingCount),
            if (place.isNotEmpty) Text(place, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            if (price != null) Text(price, style: ZV31Text.bodyStrong.copyWith(color: z.primary)),
          ]),
        ),
        IconButton(
          key: Key('salon-heart-${salon.id}'),
          tooltip: s['beFav'],
          onPressed: onFavorite,
          icon: Icon(favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 22, color: favorite ? ZHomeColors.favorite : z.inkMuted),
        ),
      ]),
    );
  }
}
