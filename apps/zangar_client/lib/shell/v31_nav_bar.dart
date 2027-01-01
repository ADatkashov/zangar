import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/text_fit.dart';

import '../ui/strings.dart';

/// One tab of [ClientNavBar].
class ClientNavItem {
  const ClientNavItem({required this.key, this.icon, this.glyph, required this.label}) : assert((icon == null) != (glyph == null));
  final Key key;

  /// A Material icon, for the tab the shared glyph set has nothing for.
  final IconData? icon;
  final ZV31Glyph? glyph;
  final String label;
}

/// The four tabs of the app, for the shell and for the screens that keep the bar above it.
List<ClientNavItem> clientNavItems(Strings s) => [
      ClientNavItem(key: const Key('tab-home'), glyph: ZV31Glyph.home, label: s['tabHome']),
      ClientNavItem(key: const Key('tab-catalog'), icon: Icons.grid_view_outlined, label: s['tabCatalog']),
      ClientNavItem(key: const Key('tab-requests'), glyph: ZV31Glyph.list, label: s['tabRequests']),
      ClientNavItem(key: const Key('tab-profile'), glyph: ZV31Glyph.user, label: s['tabProfile']),
    ];

/// `V3/NavBar/Client` as [ZV31NavBar] draws it, with the shared V3.1 glyphs; the set has no grid for the
/// Services tab, which keeps a Material icon.
class ClientNavBar extends StatelessWidget {
  const ClientNavBar({super.key, required this.items, required this.index, required this.onSelected});
  final List<ClientNavItem> items;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: z.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(z.radiusMedia)), boxShadow: ZV31.dockShadow),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: EdgeInsets.fromLTRB(8, 10, 8, math.max(20, MediaQuery.viewPaddingOf(context).bottom)),
          // The labels share the width four ways: past this scale a single word would break.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, item) in items.indexed)
                Expanded(
                  child: Semantics(
                    selected: i == index,
                    button: true,
                    child: InkResponse(
                      key: item.key,
                      onTap: () => onSelected(i),
                      containedInkWell: true,
                      highlightShape: BoxShape.rectangle,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 56,
                          height: 32,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(color: i == index ? z.primarySoft : null, shape: const StadiumBorder()),
                          child: item.glyph == null
                              ? Icon(item.icon, size: 24, color: i == index ? z.onPrimarySoft : z.inkMuted)
                              : ZV31Icon(item.glyph!, size: 24, color: i == index ? z.onPrimarySoft : z.inkMuted),
                        ),
                        const SizedBox(height: 4),
                        // A label wider than its quarter shrinks rather than breaking in the middle ("Тапсырыстар").
                        UnbrokenText(item.label, style: ZV31Text.microStrong.copyWith(color: i == index ? z.ink : z.inkMuted)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
