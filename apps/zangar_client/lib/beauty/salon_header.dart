import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../checkout/checkout_common.dart' show networkImage;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatTime;
import 'beauty_ui.dart';
import 'salon_list_card.dart';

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

/// Full-bleed gallery with back, share and favourite on top of it.
class SalonGallery extends StatelessWidget {
  const SalonGallery({super.key, required this.detail, required this.favorite, required this.onFavorite, required this.onShare});
  final SalonDetail detail;
  final bool favorite;
  final VoidCallback onFavorite;
  final void Function(BuildContext context) onShare;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final photos = detail.gallery.isNotEmpty ? detail.gallery : [?detail.salon.photoUrl];
    Widget round(Key key, IconData icon, String label, VoidCallback onTap, [Color? color]) => IconButton(
          key: key,
          tooltip: label,
          onPressed: onTap,
          style: IconButton.styleFrom(backgroundColor: c.card.withValues(alpha: 0.92), minimumSize: const Size(48, 48)),
          icon: Icon(icon, color: color ?? c.ink),
        );
    return SizedBox(
      height: u(560),
      child: Stack(children: [
        Positioned.fill(
          child: photos.isEmpty
              ? ColoredBox(color: c.tile, child: Icon(Icons.storefront_rounded, size: u(180), color: c.icon))
              : ZServiceGallery(
                  count: photos.length,
                  imageBuilder: (context, i) => networkImage(photos[i], cacheKey: 'salon-${detail.salon.id}-$i') ?? const SizedBox.shrink(),
                ),
        ),
        Positioned(
          left: u(24),
          right: u(24),
          top: MediaQuery.paddingOf(context).top + u(16),
          child: Row(children: [
            round(const Key('salon-back'), Icons.arrow_back_rounded, s['detailsBack'], () => Navigator.of(context).maybePop()),
            const Spacer(),
            Builder(builder: (context) => round(const Key('salon-share'), Icons.ios_share_rounded, s['beShare'], () => onShare(context))),
            SizedBox(width: u(14)),
            round(const Key('salon-favorite'), favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, s['beFav'], onFavorite, favorite ? ZHomeColors.favorite : null),
          ]),
        ),
      ]),
    );
  }
}

/// Name, rating, opening state, address and the action pills.
class SalonSummary extends StatelessWidget {
  const SalonSummary({super.key, required this.detail, required this.onReviews});
  final SalonDetail detail;
  final VoidCallback onReviews;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final salon = detail.salon;
    final destination = MapDestination.tryParse(salon.latitude, salon.longitude);
    final address = salon.address ?? '';
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), u(30), u(37), u(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: Text(salon.name, key: const Key('salon-name'), style: zHomeText(size: u(50), weight: FontWeight.w800, color: c.ink, height: 1.15))),
        SizedBox(height: u(12)),
        Wrap(spacing: u(16), crossAxisAlignment: WrapCrossAlignment.center, children: [
          BeautyRating(rating: salon.rating, count: salon.ratingCount),
          if (detail.hours.isNotEmpty) Text(openText(s, detail.hours, CityTime.now()), style: zHomeText(size: u(27), weight: FontWeight.w700, color: c.accent)),
        ]),
        if (address.isNotEmpty) ...[
          SizedBox(height: u(10)),
          Row(children: [
            Icon(Icons.location_on_outlined, size: u(34), color: c.hint),
            SizedBox(width: u(8)),
            Expanded(child: Text(address, style: zHomeText(size: u(28), color: c.hint, height: 1.25))),
          ]),
        ],
        SizedBox(height: u(24)),
        Row(children: [
          if (destination != null || address.isNotEmpty) ...[
            Expanded(
              child: BeautyChip(
                key: const Key('salon-route'),
                label: s['beRoute'],
                icon: Icons.directions_outlined,
                selected: false,
                onTap: () => openInMaps(context, action: destination == null ? MapAction.show : MapAction.route, destination: destination, address: address),
              ),
            ),
            SizedBox(width: u(16)),
          ],
          Expanded(child: BeautyChip(key: const Key('salon-reviews'), label: s['beReviewsAction'], icon: Icons.star_border_rounded, selected: false, onTap: onReviews)),
        ]),
      ]),
    );
  }
}
