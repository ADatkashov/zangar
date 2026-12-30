import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import '../verticals/vertical_module.dart';

/// Services and each other direction's favourites.
class FavoritesTabs extends StatelessWidget {
  const FavoritesTabs({super.key, required this.registry, required this.homeLabel, required this.selected, required this.onSelected});
  final VerticalRegistry registry;
  final String homeLabel;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    Widget tab(Key key, String label, String? code) => Padding(
          padding: EdgeInsets.only(right: u(14)),
          child: ChoiceChip(
            key: key,
            label: Text(label, style: zHomeText(size: u(28), weight: FontWeight.w800, color: selected == code ? c.accent : c.ink)),
            selected: selected == code,
            showCheckmark: false,
            selectedColor: c.accentSoft,
            backgroundColor: c.card,
            side: BorderSide(color: selected == code ? c.accent : c.cardBorder),
            onSelected: (_) => onSelected(code),
          ),
        );
    return ListenableBuilder(
      listenable: registry,
      builder: (context, _) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.fromLTRB(u(40), u(4), u(40), u(12)),
        child: Row(children: [
          tab(const Key('favorites-tab-services'), homeLabel, null),
          for (final m in registry.modules) tab(Key('favorites-tab-${m.code}'), m.favoritesLabel(s), m.code),
        ]),
      ),
    );
  }
}
