import 'package:material_ui/material_ui.dart';

import '../account/account_widgets.dart';
import '../ui/strings.dart';
import '../verticals/vertical_module.dart';

/// The value of the «Мастера» segment; a direction's code can never equal it.
const favoritesMasters = '#masters';

/// Services, masters and each other direction's favourites, as the V3.1 segmented control (127:104328).
class FavoritesTabs extends StatelessWidget {
  const FavoritesTabs({super.key, required this.registry, required this.homeLabel, required this.selected, required this.onSelected});
  final VerticalRegistry registry;
  final String homeLabel;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AccountTheme(builder: (context) {
      return ListenableBuilder(
        listenable: registry,
        builder: (context, _) {
          final entries = [
            (const Key('favorites-tab-services'), homeLabel, null),
            (const Key('favorites-tab-masters'), s['favMastersTab'], favoritesMasters),
            // A selected tab stays while it is open, even when its last item is removed.
            for (final m in registry.modules)
              if (m.hasFavorites || selected == m.code) (Key('favorites-tab-${m.code}'), m.favoritesLabel(s), m.code),
          ];
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: AccountSegments<String?>(segments: entries, selected: selected, onSelected: onSelected),
          );
        },
      );
    });
  }
}
