import 'package:material_ui/material_ui.dart';

import '../localization/loc.dart';
import '../v31_tabs.dart';

/// The parts drawn on the phone overview (Figma 9615:422269): overview, promo codes, campaigns.
const _drawn = [0, 2, 3];

/// The chip row of the Marketing section. [tabs] maps the part index to its label key.
///
/// On a phone the drawn chips lead and the parts without a frame follow them. On a [subPage] (the promo code and
/// campaign lists, 9630:426787 and 9630:427459) only those two chips are drawn; Back returns to all of them.
class MarketingTabs extends StatelessWidget {
  const MarketingTabs({super.key, required this.tabs, required this.selected, required this.onSelected, required this.subPage});
  final Map<int, String> tabs;
  final int selected;
  final ValueChanged<int> onSelected;
  final bool subPage;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final phone = MediaQuery.sizeOf(context).width < v31PhoneWidth;
    final order = subPage
        ? const [2, 3]
        : phone
        ? [..._drawn, for (final i in tabs.keys) if (!_drawn.contains(i)) i]
        : tabs.keys;
    return Padding(
      padding: EdgeInsets.only(top: phone ? 4 : 16, bottom: subPage ? 4 : 0),
      child: V31TabChips(wrap: subPage, items: [
        for (final i in order)
          (key: Key('mkt-tab-$i'), label: l[tabs[i]!], selected: selected == i, onTap: () => onSelected(i)),
      ]),
    );
  }
}
