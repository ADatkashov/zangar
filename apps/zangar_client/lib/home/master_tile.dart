import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../service_details/strings_details.dart' show groupedNumber, ratingLabel;
import '../shell/scope.dart';
import '../ui/strings.dart';
import 'home_cards.dart';
import 'home_models.dart';
import 'master_screen.dart';

/// A master in the "Masters nearby" block; opens the profile.
class HomeMasterTile extends StatelessWidget {
  const HomeMasterTile({super.key, required this.item});
  final HomeMaster item;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final m = item.master;
    final home = ShellScope.of(context).home;
    return ZNearbyMasterCard(
      name: m.name,
      specialty: m.specialty,
      rating: m.rating == null ? null : ratingLabel(s.lang, m.rating!),
      reviews: m.rating == null ? null : '(${groupedNumber(m.reviewCount)})',
      photo: homePhoto(m.photoUrl),
      favorite: item.favorite,
      favoriteLabel: s['homeFavorite'],
      onFavorite: () => AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () {
        ZHaptics.selection();
        home.setMasterFavorite(m.id, !item.favorite);
      }),
      onOpen: () => openMaster(context, m.id),
    );
  }
}
