import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;
import '../home/home_models.dart';

/// V3.1 quick choice: the server's categories as round tiles, four in a row, closed by "All". The server sends
/// no category photo here, so a circle holds the category glyph.
class QuickCategoryChips extends StatelessWidget {
  const QuickCategoryChips({super.key, required this.categories, required this.onOpen, required this.allLabel, required this.onAll});

  final List<HomeCategory> categories;
  final ValueChanged<String> onOpen;
  final String allLabel;
  final VoidCallback onAll;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        Widget tile(Key key, Widget glyph, String title, VoidCallback onTap) => InkWell(
              key: key,
              onTap: onTap,
              borderRadius: BorderRadius.circular(z.radiusCard),
              child: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
                Container(
                  width: 68,
                  height: 68,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: z.surfaceAlt, shape: BoxShape.circle, border: Border.all(color: z.divider)),
                  child: glyph,
                ),
                Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
              ]),
            );
        return LayoutBuilder(builder: (context, box) {
          final width = (box.maxWidth - 3 * 8) / 4;
          return Wrap(spacing: 8, runSpacing: 12, children: [
            for (final c in categories)
              SizedBox(width: width, child: tile(Key('category-tile-${c.id}'), ZCategoryIcon(iconKey: c.icon, size: 30, color: z.primary), c.title, () => onOpen(c.id))),
            SizedBox(width: width, child: tile(const Key('all-categories'), Icon(Icons.grid_view_outlined, size: 26, color: z.ink), allLabel, onAll)),
          ]);
        });
      });
}
