import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'pro_palette.dart';

import 'pro_brand.dart';

/// Sub-screen header of the references: the brand lockup row on top, then back arrow + 22 px title
/// (and an optional muted subtitle) - the same composition the job-details screen draws.
AppBar proSubAppBar(BuildContext context, String title, {String? subtitle, Key? backKey}) {
  final z = ZangarColors.of(context);
  return AppBar(
    toolbarHeight: subtitle == null ? 108 : 128,
    automaticallyImplyLeading: false,
    titleSpacing: 0,
    title: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(padding: EdgeInsets.only(left: 16), child: ProBrandRow()),
        const SizedBox(height: 6),
        Row(
          children: [
            BackButton(
              key: backKey,
              style: const ButtonStyle(iconSize: WidgetStatePropertyAll(28)),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Manrope', fontSize: 22, fontWeight: FontWeight.w700, color: z.ink, height: 1.25),
              ),
            ),
          ],
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(left: 52, right: 16),
            child: Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: z.muted),
            ),
          ),
      ],
    ),
  );
}

class ProNavItem {
  const ProNavItem({required this.itemKey, required this.icon, required this.selectedIcon, required this.label});
  final Key itemKey;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Bottom navigation of the references: white bar, the selected tab is a rounded pastel pill
/// around icon + label, bold emerald label. Exactly the items it is given (Pro: four).
class ProBottomNav extends StatelessWidget {
  const ProBottomNav({super.key, required this.items, required this.selected, required this.onSelected});
  final List<ProNavItem> items;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final z = ZangarColors.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Material(
        color: z.card,
        elevation: 0,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: z.outline.withValues(alpha: 0.35), width: 0.5)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: Semantics(
                        selected: i == selected,
                        button: true,
                        label: items[i].label,
                        child: ExcludeSemantics(
                          child: InkWell(
                            key: items[i].itemKey,
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => onSelected(i),
                            child: Container(
                              constraints: BoxConstraints(minHeight: 60 + (scale - 1).clamp(0, 1) * 16),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                              decoration: BoxDecoration(
                                color: i == selected ? (dark ? ProPalette.navIndicatorDark : ProPalette.navIndicatorLight) : null,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    i == selected ? items[i].selectedIcon : items[i].icon,
                                    size: 30,
                                    color: i == selected ? z.primary : z.ink,
                                  ),
                                  const SizedBox(height: 2),
                                  // Scale the label down instead of clipping it: «Расписание» is
                                  // the longest and was cut to «Расписан…» at 360-400 dp.
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      items[i].label,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        height: 1.15,
                                        fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500,
                                        color: i == selected ? z.primary : z.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
