import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/checkout_common.dart' show networkImage;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatTime;
import '../service_details/strings_details.dart' show ratingLabel, reviewCountLabel;

/// Whether the salon is open now, from its working hours in the city's wall clock.
String openText(Strings s, List<WorkingDay> hours, DateTime now) {
  final minute = now.hour * 60 + now.minute;
  int minutes(String hhmm) => int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3, 5));
  for (final h in hours) {
    if (h.weekday == now.weekday && minute >= minutes(h.start) && minute < minutes(h.end)) {
      return s['beOpenUntil'].replaceAll('{t}', formatTime(DateTime(now.year, now.month, now.day, 0, minutes(h.end))));
    }
  }
  return s['beClosedNow'];
}

/// The salon's photos as the V3.1 rounded picture, or a neutral tile when there are none.
class SalonGallery extends StatelessWidget {
  const SalonGallery({super.key, required this.detail});
  final SalonDetail detail;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final photos = detail.gallery.isNotEmpty ? detail.gallery : [?detail.salon.photoUrl];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(z.radiusMedia),
        child: SizedBox(
          height: 180,
          child: photos.isEmpty
              ? ColoredBox(color: z.surfaceAlt, child: Icon(Icons.storefront_rounded, size: 56, color: z.inkMuted))
              : ZServiceGallery(
                  count: photos.length,
                  imageBuilder: (context, i) => networkImage(photos[i], cacheKey: 'salon-${detail.salon.id}-$i') ?? const SizedBox.shrink(),
                ),
        ),
      ),
    );
  }
}

/// Name, rating (opens the reviews), address and opening state.
class SalonSummary extends StatelessWidget {
  const SalonSummary({super.key, required this.detail, required this.onReviews});
  final SalonDetail detail;
  final VoidCallback onReviews;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final salon = detail.salon;
    final place = [
      if (salon.address != null && salon.address!.isNotEmpty) salon.address!,
      if (detail.hours.isNotEmpty) openText(s, detail.hours, CityTime.now()),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: Text(salon.name, key: const Key('salon-name'), style: ZV31Text.headline.copyWith(color: z.ink))),
        InkWell(
          key: const Key('salon-reviews'),
          onTap: onReviews,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              heightFactor: 1,
              child: salon.rating == null || salon.ratingCount == 0
                  ? Text(s['beNoRating'], style: ZV31Text.caption.copyWith(color: z.inkMuted))
                  : ZV31Rating(value: ratingLabel(s.lang, salon.rating!), count: reviewCountLabel(s.lang, salon.ratingCount)),
            ),
          ),
        ),
        if (place.isNotEmpty) Text(place, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ]),
    );
  }
}
