import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_ui.dart';
import 'salon_list_card.dart';
import 'salon_screen.dart';

/// Favourite salons as a tab of the favourites screen.
class BeautyFavoritesView extends StatefulWidget {
  const BeautyFavoritesView({super.key, required this.store});
  final BeautyStore store;

  @override
  State<BeautyFavoritesView> createState() => _BeautyFavoritesViewState();
}

class _BeautyFavoritesViewState extends State<BeautyFavoritesView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.store.loadFavorites());
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final list = widget.store.favoriteSalons;
        if (list == null) {
          return widget.store.favoritesFailed
              ? ListView(children: [
                  BeautyMessage(key: const Key('beauty-favorites-error'), icon: Icons.cloud_off_rounded, title: s['beLoadFailed'], action: s['retry'], onAction: widget.store.loadFavorites),
                ])
              : const Center(child: CircularProgressIndicator());
        }
        return RefreshIndicator(
          onRefresh: widget.store.loadFavorites,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
            children: [
              if (list.isEmpty) BeautyMessage(key: const Key('beauty-favorites-empty'), icon: Icons.favorite_border_rounded, title: s['beFavEmpty'], body: s['beFavEmptySub']),
              for (final salon in list)
                Padding(
                  padding: EdgeInsets.only(bottom: u(20)),
                  child: SalonListCard(
                    salon: salon,
                    favorite: true,
                    onFavorite: () => widget.store.setFavorite(salon, false),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SalonScreen(store: widget.store, salonId: salon.id))),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
