import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../service_details/strings_details.dart' show groupedNumber, ratingLabel;
import '../ui/strings.dart';
import 'home_cards.dart';
import 'home_models.dart';
import 'home_row.dart';
import 'master_screen.dart';

/// A master in the "Masters nearby" block: a flat row that opens the profile, where the heart is.
class HomeMasterTile extends StatelessWidget {
  const HomeMasterTile({super.key, required this.item});
  final HomeMaster item;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final m = item.master;
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final initials = m.name.split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p.characters.first).join();
    return HomeRow(
      leading: ZV31Avatar(initials: initials, photo: homeImage(m.photoUrl)),
      title: m.name,
      subtitle: Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (m.specialty != null) Text('${m.specialty} ·', style: muted),
        if (m.rating == null)
          Text(s['homeNoReviews'], style: muted)
        else ...[
          ZV31Icon(ZV31Glyph.star, size: 14, color: z.accent),
          Text('${ratingLabel(s.lang, m.rating!)} (${groupedNumber(m.reviewCount)})', style: muted),
        ],
      ]),
      onTap: () => openMaster(context, m.id),
    );
  }
}
