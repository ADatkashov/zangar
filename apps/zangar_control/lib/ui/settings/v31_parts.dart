import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../dispute_v31.dart';
import '../strings.dart' show formatWhen;

export '../dispute_v31.dart' show V31Heading, V31Line, V31Menu, V31Pane, V31Pill, v31Scope;

/// V3.1 building blocks of the settings screens (Figma 127:247286 … 127:247663): tab chips, table card, side panel.

const v31SideWidth = 360.0;

/// A table beside its 360 px side panel needs this much width (the 1440 frame leaves 1184).
bool v31Split(BuildContext context, double width) => v31Desk(context, width);

/// `12 мар 2026`.
String v31Day(String lang, DateTime t) => '${formatWhen(lang, t).split(',').first} ${t.year}';

/// `51a0…c2`: enough to tell two subjects apart, as the frames show identifiers.
String v31Id(String id) => id.length > 14 ? '${id.substring(0, 4)}…${id.substring(id.length - 2)}' : id;

/// A section tab of the frames: 40 px chip, selected adds border and tint.
class V31TabChip extends StatelessWidget {
  const V31TabChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusChip);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? z.primarySoft : z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? z.primary : z.controlBorder, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(label, style: ZV31Text.label.copyWith(color: selected ? z.onPrimarySoft : z.ink)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A column of [V31Table]: its header and its share of the width.
typedef V31Col = (String, int);

/// A row of [V31Table].
typedef V31Row = ({Key? key, List<Widget> cells, bool selected, VoidCallback? onTap});

/// The table card of the frames: muted header on the alternate surface, divided rows, the selected row tinted.
class V31Table extends StatelessWidget {
  const V31Table({super.key, required this.columns, required this.rows, this.trailingWidth = 0});
  final List<V31Col> columns;
  final List<V31Row> rows;

  /// A fixed last column without a header (row menu); a row then carries one more cell than [columns].
  final double trailingWidth;

  Widget _line(List<Widget> cells) => Row(
    children: [
      for (final (i, (_, flex)) in columns.indexed)
        Expanded(
          flex: flex,
          child: Padding(padding: const EdgeInsets.only(right: 12), child: cells[i]),
        ),
      if (trailingWidth > 0)
        SizedBox(width: trailingWidth, child: cells.length > columns.length ? cells.last : null),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return V31Pane(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: z.surfaceAlt,
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.centerLeft,
            child: _line([
              for (final (label, _) in columns)
                Text(label, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
              if (trailingWidth > 0) const SizedBox.shrink(),
            ]),
          ),
          for (final row in rows)
            Semantics(
              key: row.key,
              selected: row.selected,
              container: true,
              child: Material(
                color: row.selected ? z.primarySoft : z.surface,
                child: InkWell(
                  onTap: row.onTap,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 53),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: z.divider))),
                    alignment: Alignment.centerLeft,
                    child: DefaultTextStyle.merge(
                      style: ZV31Text.body.copyWith(color: z.ink),
                      child: _line(row.cells),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The danger action of the frames: tinted, not filled red.
ButtonStyle v31DangerStyle(BuildContext context) {
  final z = ZV31.of(context);
  return FilledButton.styleFrom(
    backgroundColor: z.dangerBg,
    foregroundColor: z.dangerFg,
    minimumSize: const Size(0, 48),
  );
}

ZV31Tone v31IntegrationTone(String status) => switch (status) {
  'connected' => ZV31Tone.success,
  'sandbox' => ZV31Tone.info,
  'not_configured' => ZV31Tone.warning,
  _ => ZV31Tone.neutral,
};

/// A titled card of the settings frames.
class V31Card extends StatelessWidget {
  const V31Card({super.key, this.title, required this.children, this.trailing});
  final String? title;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => V31Pane(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Row(
            spacing: 12,
            children: [
              Expanded(child: V31Heading(title!)),
              ?trailing,
            ],
          ),
        ...children,
      ],
    ),
  );
}

/// `V3/Segmented` with a widget key on each segment's label (the shared component takes plain labels only).
class V31Segments<T> extends StatelessWidget {
  const V31Segments({super.key, required this.segments, required this.selected, required this.onSelected});
  final List<(T, String, Key)> segments;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return Material(
      color: z.surfaceAlt,
      borderRadius: radius,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (value, label, key) in segments)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: value == selected,
                  inMutuallyExclusiveGroup: true,
                  child: InkWell(
                    onTap: () => onSelected(value),
                    borderRadius: radius,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(4),
                      decoration: value == selected
                          ? BoxDecoration(
                              color: z.surface,
                              borderRadius: radius,
                              border: Border.all(color: z.controlBorder),
                            )
                          : null,
                      child: Text(
                        label,
                        key: key,
                        textAlign: TextAlign.center,
                        style: ZV31Text.label.copyWith(color: value == selected ? z.ink : z.inkMuted),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The square icon tile in front of a row of the security and notification frames.
class V31IconTile extends StatelessWidget {
  const V31IconTile(this.glyph, {super.key});
  final ZV31Glyph glyph;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusThumb)),
      child: ZV31Icon(glyph, size: 20, color: z.ink),
    );
  }
}

/// A row of those frames: optional tile, title over a muted line, an action or a value at the end.
class V31ListRow extends StatelessWidget {
  const V31ListRow({super.key, this.leading, required this.title, this.subtitle, this.trailing, this.onTap});
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 66),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            spacing: 12,
            children: [
              ?leading,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                    if (subtitle != null) Text(subtitle!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
