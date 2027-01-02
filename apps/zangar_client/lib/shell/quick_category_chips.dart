import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart' show AccountTheme;
import '../home/home_models.dart';
import '../home/word_fit.dart';

/// A category name as a circle writes it: without a trailing explanation in brackets ("Климат (кондиционеры)" is
/// "Климат"). The full name stays the spoken label and the catalog's title.
String categoryShortName(String title) {
  final short = title.replaceFirst(RegExp(r'\s*\([^()]*\)\s*$'), '');
  return short.isEmpty ? title : short;
}

/// V3.1 quick choice (127:102846): round pictures, four in a row, closed by "All". Where the server has no picture
/// the circle holds the category glyph. With large text there are fewer columns, so no word is broken.
class QuickCategoryChips extends StatelessWidget {
  const QuickCategoryChips({super.key, required this.categories, required this.onOpen, required this.allLabel, required this.onAll, this.photoOf});

  final List<HomeCategory> categories;
  final ValueChanged<String> onOpen;
  final String allLabel;
  final VoidCallback onAll;
  final Widget? Function(String id)? photoOf;

  static const _gap = 8.0;
  static const _circle = 72.0;

  @override
  Widget build(BuildContext context) => AccountTheme(builder: (context) {
        final z = ZV31.of(context);
        final label = ZV31Text.captionStrong.copyWith(color: z.ink);
        Widget tile(Key key, Widget glyph, Widget? photo, String title, String spoken, VoidCallback onTap) => InkWell(
              key: key,
              onTap: onTap,
              borderRadius: BorderRadius.circular(z.radiusCard),
              child: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
                Container(
                  width: _circle,
                  height: _circle,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: z.surface, shape: BoxShape.circle, border: Border.all(color: z.divider)),
                  child: ClipOval(
                    child: ColoredBox(
                      color: z.surfaceAlt,
                      child: Stack(fit: StackFit.expand, children: [Center(child: glyph), ?photo]),
                    ),
                  ),
                ),
                Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, semanticsLabel: spoken, style: label),
              ]),
            );
        final names = [for (final c in categories) categoryShortName(c.title), allLabel];
        return LayoutBuilder(builder: (context, box) {
          final word = widestWord(context, names, label);
          double widthFor(int columns) => (box.maxWidth - (columns - 1) * _gap) / columns;
          final columns = [4, 3].firstWhere((n) => widthFor(n) >= _circle && widthFor(n) >= word, orElse: () => 2);
          final width = widthFor(columns);
          return Wrap(spacing: _gap, runSpacing: 10, children: [
            for (final (i, c) in categories.indexed)
              SizedBox(
                width: width,
                child: tile(Key('category-tile-${c.id}'), ZCategoryIcon(iconKey: c.icon, size: 30, color: z.primary), photoOf?.call(c.id), names[i], c.title, () => onOpen(c.id)),
              ),
            SizedBox(width: width, child: tile(const Key('all-categories'), Icon(Icons.grid_view_outlined, size: 24, color: z.ink), null, allLabel, allLabel, onAll)),
          ]);
        });
      });
}
