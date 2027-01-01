import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../service_details/strings_details.dart' show groupedNumber, ratingLabel;
import '../shell/scope.dart';
import '../ui/strings.dart';
import 'home_cards.dart';
import 'home_models.dart';
import 'master_screen.dart';
import 'v31_widgets.dart';

/// A master in the "Masters nearby" block; opens the profile.
class HomeMasterTile extends StatelessWidget {
  const HomeMasterTile({super.key, required this.item});
  final HomeMaster item;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final m = item.master;
    final home = ShellScope.of(context).home;
    final z = ZV31.of(context);
    final initials = m.name.split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p.characters.first).join();
    return V31ItemCard(
      thumb: V31Thumb(size: 48, round: true, image: homePhoto(m.photoUrl, logicalWidth: 48), fallback: Text(initials, style: ZV31Text.captionStrong.copyWith(color: z.onPrimarySoft))),
      title: m.name,
      meta: m.specialty,
      extra: m.rating == null ? null : V31Rating(value: ratingLabel(s.lang, m.rating!), count: '(${groupedNumber(m.reviewCount)})'),
      trailing: V31Heart(
        key: const Key('favorite-toggle'),
        disc: false,
        favorite: item.favorite,
        label: s['homeFavorite'],
        onTap: () => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () {
          ZHaptics.selection();
          home.setMasterFavorite(m.id, !item.favorite);
        }),
      ),
      onTap: () => openMaster(context, m.id),
    );
  }
}
