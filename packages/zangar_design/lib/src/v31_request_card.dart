import 'package:material_ui/material_ui.dart';

import 'tokens.g.dart';
import 'v31_cards.dart';
import 'v31_icons.dart';
import 'v31_layout.dart';
import 'v31_theme.dart';

/// `V3/RequestCard` (127:100316): a new request to decide, with its deadline, what the system suggests and the two
/// answers. The caller gives the words and the buttons; nothing is shown that it does not pass.
class ZV31RequestCard extends StatelessWidget {
  const ZV31RequestCard({
    super.key,
    this.deadline,
    required this.kind,
    required this.title,
    this.price,
    this.meta,
    this.suggestion,
    this.primary,
    this.secondary,
    this.urgent = false,
    this.onTap,
  });

  /// The time left to answer.
  final ZV31StatusTag? deadline;

  /// What this is, such as «Новая заявка».
  final String kind;
  final String title;
  final String? price;
  final String? meta;

  /// A checked hint, such as who is free at that time.
  final String? suggestion;

  /// The accept button; takes the width the [secondary] one leaves.
  final Widget? primary;

  /// The decline button, 120 px wide or as wide as its word needs.
  final Widget? secondary;

  /// Little time is left: the border turns to the danger colour.
  final bool urgent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final heading = Text(title, style: ZV31Text.subtitle.copyWith(color: z.ink));
    return Material(
      color: z.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(z.radiusCard),
        side: BorderSide(color: urgent ? z.dangerFg : z.divider),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  ?deadline,
                  Text(kind, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ],
              ),
              if (price == null)
                heading
              else
                ZV31EndOrBelow(
                  start: heading,
                  end: Text(price!, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                ),
              if (meta != null) Text(meta!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              if (suggestion != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusCard)),
                  child: Row(
                    spacing: 8,
                    children: [
                      ZV31Icon(ZV31Glyph.user, size: 18, color: z.primary),
                      Expanded(
                        child: Text(suggestion!, style: ZV31Text.captionStrong.copyWith(color: z.ink)),
                      ),
                    ],
                  ),
                ),
              if (primary != null || secondary != null)
                Theme(data: _requestButtons(Theme.of(context)), child: _answers(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _answers(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      // Large text or a narrow card: one under the other, the main answer first.
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      if (bounds.maxWidth / scale < 260 || primary == null || secondary == null) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [?primary, ?secondary]);
      }
      return Row(
        spacing: 8,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: 120, maxWidth: (bounds.maxWidth - 8) / 2),
            child: IntrinsicWidth(child: secondary),
          ),
          Expanded(child: primary!),
        ],
      );
    },
  );
}

/// Buttons inside the card are 48 px high with 16 px sides, so «Отклонить» fits the frame's 120 px.
ThemeData _requestButtons(ThemeData theme) {
  const size = WidgetStatePropertyAll(Size(48, 48));
  const padding = WidgetStatePropertyAll<EdgeInsetsGeometry>(EdgeInsets.symmetric(horizontal: 16));
  return theme.copyWith(
    filledButtonTheme: FilledButtonThemeData(style: theme.filledButtonTheme.style?.copyWith(minimumSize: size)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: theme.outlinedButtonTheme.style?.copyWith(minimumSize: size, padding: padding),
    ),
  );
}
