import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_icons.dart';
import 'v31_theme.dart';

/// `V3/Rating` Type=Inline: a star, the rating and an optional count, such as `· 126 отзывов`. Pass real data only.
class ZV31Rating extends StatelessWidget {
  const ZV31Rating({super.key, required this.value, this.count, this.semanticLabel});

  final String value;
  final String? count;

  /// What the star stands for, for screen readers, such as `Рейтинг`.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          ZV31Icon(ZV31Glyph.star, size: 16, color: z.accent, semanticLabel: semanticLabel),
          Text(value, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
          if (count != null)
            Flexible(
              child: Text(count!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ),
        ],
      ),
    );
  }
}

/// `V3/Rating` Type=Input: five 48 px stars. [value] is 0 to 5; a null [onChanged] shows it read only.
class ZV31RatingInput extends StatelessWidget {
  const ZV31RatingInput({super.key, required this.value, required this.onChanged, required this.labelFor});

  final int value;
  final ValueChanged<int>? onChanged;

  /// The screen reader label of the star that gives [int] stars, such as `Оценка 4 из 5`.
  final String Function(int stars) labelFor;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Wrap(
      spacing: 4,
      children: [
        for (var stars = 1; stars <= 5; stars++)
          Semantics(
            button: onChanged != null,
            selected: stars == value,
            label: labelFor(stars),
            child: InkResponse(
              onTap: onChanged == null ? null : () => onChanged!(stars),
              radius: 24,
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: ZV31Icon(
                    stars <= value ? ZV31Glyph.star : ZV31Glyph.starOutline,
                    size: 32,
                    color: stars <= value ? z.accent : z.controlBorder,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
