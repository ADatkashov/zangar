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

/// A salon in the catalog (127:104758: picture, name, one line of rating and distance, lowest price) and in
/// favourites, which also show the address and the heart that removes the salon.
class SalonListCard extends StatelessWidget {
  const SalonListCard({super.key, required this.salon, required this.onTap, this.onFavorite});
  final SalonCard salon;
  final VoidCallback onTap;

  /// Set only in favourites.
  final VoidCallback? onFavorite;

  /// «★ 4,8 (64) · 1,2 км»; a screen reader gets the count in words.
  Widget _facts(BuildContext context) {
    final s = Strings.of(context);
    final rated = salon.rating != null && salon.ratingCount > 0;
    final rating = rated ? ratingLabel(s.lang, salon.rating!) : null;
    final distance = salon.distanceMeters == null ? null : distanceText(s, salon.distanceMeters!);
    final muted = ZV31.of(context).inkMuted;
    return Text.rich(
      TextSpan(children: [
        // An icon, not «★»: the app's font has no such character.
        if (rated) WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(Icons.star_rounded, size: 14, color: muted)),
        TextSpan(text: [rated ? ' $rating (${salon.ratingCount})' : s['beNoRating'], ?distance].join(' · ')),
      ]),
      semanticsLabel: [if (rated) ...[rating!, reviewCountLabel(s.lang, salon.ratingCount)] else s['beNoRating'], ?distance].join(', '),
      style: ZV31Text.caption.copyWith(color: muted),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final favorites = onFavorite != null;
    final size = favorites ? 72.0 : 88.0;
    final place = [
      if (salon.address != null && salon.address!.isNotEmpty) salon.address!,
      if (salon.distanceMeters != null) distanceText(s, salon.distanceMeters!),
    ].join(' · ');
    final price = salon.minPrice == null ? null : s['beFrom'].replaceAll('{p}', formatPrice(salon.minPrice!));
    final card = BeautyCard(
      key: Key('salon-${salon.id}'),
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(crossAxisAlignment: favorites ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
        BeautyPhoto(url: salon.photoUrl ?? salon.logoUrl, cacheKey: 'salon-${salon.id}', width: size, height: size),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
            Text(salon.name, style: ZV31Text.subtitle.copyWith(color: z.ink)),
            if (favorites) ...[
              BeautyRating(rating: salon.rating, count: salon.ratingCount),
              if (place.isNotEmpty) Text(place, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ] else
              _facts(context),
            if (price != null) Text(price, style: ZV31Text.bodyStrong.copyWith(color: z.primary)),
          ]),
        ),
        if (favorites)
          IconButton(
            key: Key('salon-heart-${salon.id}'),
            tooltip: s['beFav'],
            onPressed: onFavorite,
            icon: const Icon(Icons.favorite_rounded, size: 22, color: ZHomeColors.favorite),
          ),
      ]),
    );
    if (favorites) return card;
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(z.radiusCard), boxShadow: ZV31.cardShadow),
      child: card,
    );
  }
}
