import 'package:material_ui/material_ui.dart';

import 'home_tokens.dart';

/// Bottom navigation in the Home design: filled indigo icon and bold label for the active tab, outlined dark icons for the others.
class ZHomeNavBar extends StatelessWidget {
  const ZHomeNavBar({super.key, required this.items, required this.index, required this.onSelected, this.wrapLabels = false});
  final bool wrapLabels;
  final List<ZHomeNavItem> items;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    return Material(
      color: c.navBar,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.cardBorder, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(top: u(12), bottom: u(4)),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == index,
                      label: items[i].label,
                      onTap: () => onSelected(i),
                      excludeSemantics: true,
                      child: InkResponse(
                        key: items[i].key,
                        onTap: () => onSelected(i),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: u(96) < 48 ? 48 : u(96)),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(i == index ? items[i].activeIcon : items[i].icon, size: u(58), color: i == index ? c.accent : c.navIdle),
                              SizedBox(height: u(2)),
                              Text(
                                items[i].label,
                                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                                textAlign: TextAlign.center,
                                maxLines: wrapLabels ? null : 1,
                                overflow: wrapLabels ? TextOverflow.visible : TextOverflow.ellipsis,
                                style: zHomeText(
                                  size: u(22.5),
                                  weight: i == index ? FontWeight.w800 : FontWeight.w600,
                                  color: i == index ? c.accent : c.navIdle,
                                  height: 1.2,
                                ),
                              ),
                            ],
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
    );
  }
}

class ZHomeNavItem {
  const ZHomeNavItem({required this.key, required this.icon, required this.activeIcon, required this.label});
  final Key key;
  final IconData icon;
  final IconData activeIcon;
  final String label;
}
