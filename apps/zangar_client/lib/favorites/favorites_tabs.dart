import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../ui/strings.dart';
import '../verticals/vertical_module.dart';

/// Services and each other direction's favourites, as the V3.1 segmented control (127:104328).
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
      final z = ZV31.of(context);
      Widget tab(Key key, String label, String? code) {
        final on = selected == code;
        return Expanded(
          child: Semantics(
            button: true,
            selected: on,
            child: InkWell(
              key: key,
              borderRadius: BorderRadius.circular(z.radiusControl),
              onTap: () => onSelected(code),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: on ? BoxDecoration(color: z.surface, borderRadius: BorderRadius.circular(z.radiusControl), border: Border.all(color: z.controlBorder)) : null,
                child: Text(label, textAlign: TextAlign.center, style: ZV31Text.label.copyWith(color: on ? z.ink : z.inkMuted)),
              ),
            ),
          ),
        );
      }

      return ListenableBuilder(
        listenable: registry,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: Material(
            color: z.surfaceAlt,
            borderRadius: BorderRadius.circular(z.radiusControl),
            child: Row(children: [
              tab(const Key('favorites-tab-services'), homeLabel, null),
              for (final m in registry.modules) tab(Key('favorites-tab-${m.code}'), m.favoritesLabel(s), m.code),
            ]),
          ),
        ),
      );
    });
  }
}
