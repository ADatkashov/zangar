import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'dispute_v31.dart' show v31Scope;
import 'section_layout.dart';

/// Widths below this use the phone composition of the home screen and marketing pages.
const v31PhoneWidth = 700.0;

/// The V3.1 chip row that switches the parts of a page (Figma 127:246882, 127:246978): it wraps on a wide screen and
/// scrolls sideways on a phone.
class V31TabChips extends StatelessWidget {
  const V31TabChips({super.key, required this.items});
  final List<({Key key, String label, bool selected, VoidCallback onTap})> items;

  @override
  Widget build(BuildContext context) => v31Scope((context) {
    final chips = [
      for (final i in items)
        KeyedSubtree(
          key: i.key,
          child: ZV31Chip(label: i.label, selected: i.selected, onTap: i.onTap),
        ),
    ];
    if (MediaQuery.sizeOf(context).width < v31PhoneWidth) {
      return ScrollableTabs(
        children: [for (final c in chips) Padding(padding: const EdgeInsets.only(right: 8), child: c)],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Wrap(spacing: 8, children: chips),
    );
  });
}
