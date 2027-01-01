import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show cardShadow;
import '../service_details/strings_details.dart' show ratingLabel;
import '../ui/strings.dart';
import 'home_cards.dart' show homePhoto;
import 'home_models.dart';

/// The profile card of V3.1 127:103120: photo or initials, name, specialty and partner, the verified tag and the
/// figures the server has. A figure the server does not give has no tile.
class MasterProfileCard extends StatelessWidget {
  const MasterProfileCard({super.key, required this.data});
  final HomeMasterProfile data;

  static const _avatar = 112.0;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final m = data.master.master;
    final about = [m.specialty, data.partnerName].whereType<String>().join(' · ');
    final initials = m.name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
    final fallback = ColoredBox(color: z.primarySoft, child: Center(child: Text(initials, style: ZV31Text.display.copyWith(color: z.onPrimarySoft))));
    final stats = [
      if (m.rating != null) (ratingLabel(s.lang, m.rating!), s['masterStatRating'], true),
      if (m.rating != null) ('${m.reviewCount}', s['masterStatReviews'], false),
      if (data.experienceYears != null) ('${data.experienceYears}', s['masterStatYears'], false),
    ];
    return DecoratedBox(
      decoration: ShapeDecoration(color: z.surface, shadows: cardShadow, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusCard))),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(spacing: 8, children: [
          ClipOval(child: SizedBox.square(dimension: _avatar, child: homePhoto(m.photoUrl, logicalWidth: _avatar) ?? fallback)),
          Text(m.name, textAlign: TextAlign.center, style: ZV31Text.headline.copyWith(color: z.ink)),
          if (about.isNotEmpty) Text(about, textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          if (m.verified) ZV31StatusTag(s['masterVerified'], tone: ZV31Tone.success),
          if (stats.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
                  for (final (value, label, star) in stats) Expanded(child: _Stat(value: value, label: label, star: star)),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.star});
  final String value;
  final String label;
  final bool star;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, spacing: 4, children: [
              if (star) ZV31Icon(ZV31Glyph.star, size: 18, color: z.accent),
              Flexible(child: Text(value, style: ZV31Text.title.copyWith(color: z.ink))),
            ]),
            Text(label, textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ]),
        ),
      ),
    );
  }
}
