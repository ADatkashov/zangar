import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show weekdayShort;
import 'beauty_ui.dart';

/// The weekly hours (equal neighbouring days joined) and the salon actions: route, share, favourite.
class SalonAbout extends StatelessWidget {
  const SalonAbout({super.key, required this.detail, required this.favorite, required this.onFavorite, required this.onShare});
  final SalonDetail detail;
  final bool favorite;
  final VoidCallback onFavorite;
  final void Function(BuildContext context) onShare;

  List<(String, String)> _hours(Strings s) {
    final rows = <(int, int, String)>[];
    for (var day = 1; day <= 7; day++) {
      final text = detail.hours.where((h) => h.weekday == day).map((h) => '${h.start}–${h.end}').firstOrNull ?? s['beDayOff'];
      if (rows.isNotEmpty && rows.last.$3 == text) {
        rows.last = (rows.last.$1, day, text);
      } else {
        rows.add((day, day, text));
      }
    }
    // 2024-01-01 was a Monday: only the weekday name is used.
    String name(int day) => weekdayShort(s.lang, DateTime(2024, 1, day));
    return [for (final (from, to, text) in rows) (from == to ? name(from) : '${name(from)}–${name(to)}', text)];
  }

  Widget _row(BuildContext context, Key key, IconData icon, String title, VoidCallback onTap, {String? subtitle, bool opens = true}) {
    final z = ZV31.of(context);
    return ZV31ListRow(
      key: key,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
      showChevron: opens,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
        child: Icon(icon, size: 20, color: z.ink),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final salon = detail.salon;
    final destination = MapDestination.tryParse(salon.latitude, salon.longitude);
    final address = salon.address ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(key: const Key('salon-about'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (detail.hours.isNotEmpty)
          DecoratedBox(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(z.radiusCard), boxShadow: ZV31.cardShadow),
            child: BeautyCard(
            padding: const EdgeInsets.all(12),
            child: Column(spacing: 12, children: [
              for (final (days, hours) in _hours(s))
                Row(children: [
                  Expanded(child: Text(days, style: ZV31Text.body.copyWith(color: z.inkMuted))),
                  Text(hours, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                ]),
            ]),
          ),
          ),
        if (destination != null || address.isNotEmpty)
          _row(context, const Key('salon-route'), Icons.location_on_outlined, s['beRoute'], subtitle: address.isEmpty ? null : address,
              () => openInMaps(context, action: destination == null ? MapAction.show : MapAction.route, destination: destination, address: address)),
        Builder(builder: (context) => _row(context, const Key('salon-share'), Icons.ios_share_rounded, s['beShare'], () => onShare(context))),
        _row(context, const Key('salon-favorite'), favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, s['beFav'], onFavorite, opens: false),
      ]),
    );
  }
}
