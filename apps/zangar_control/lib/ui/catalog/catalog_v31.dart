import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../people_v31.dart';
import '../strings.dart';
import 'catalog_v31_loc.dart';

// V3.1 blocks of the catalog and geography screens (Figma 127:246659, 246747, 246827, 250774, 250814).

/// Width of the detail panel beside a catalog table.
const kCatalogPanelWidth = 340.0;

String catText(BuildContext context, String key) {
  final lang = Strings.of(context).lang;
  return (catalogV31[lang] ?? catalogV31['ru']!)[key] ?? catalogV31['ru']![key]!;
}

/// Unsaved input of a panel form, kept while the operator is on another tab or section.
class PanelDraft {
  PanelDraft(this.id, this.values);

  /// The edited record; empty for a new one.
  final String id;
  final Map<String, Object> values;
}

/// `V3/Chip` like `PChip`, with a label that wraps instead of overflowing at large text scales.
class V31Chip extends StatelessWidget {
  const V31Chip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusChip);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? z.primarySoft : z.surface,
                borderRadius: radius,
                border: Border.all(color: selected ? z.primary : z.controlBorder, width: selected ? 1.5 : 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: Text(label, style: ZV31Text.label.copyWith(color: selected ? z.onPrimarySoft : z.ink))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class V31Column {
  const V31Column(this.label, {this.width, this.flex = 1, this.end = false});
  final String label;

  /// Fixed width; null takes a [flex] share of the rest.
  final double? width;
  final int flex;
  final bool end;
}

class V31Row {
  const V31Row({this.key, required this.cells, this.selected = false, this.onTap});
  final Key? key;
  final List<Widget> cells;
  final bool selected;
  final VoidCallback? onTap;
}

/// `V3/TableCell` composition: tinted head, 52 px rows with dividers, the selected row tinted.
class V31Table extends StatelessWidget {
  const V31Table({super.key, required this.columns, required this.rows});
  final List<V31Column> columns;
  final List<V31Row> rows;

  Widget _line(List<Widget> cells, double minHeight) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: minHeight),
    child: Row(
      children: [
        for (final (i, c) in columns.indexed)
          () {
            final cell = Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Align(alignment: c.end ? Alignment.centerRight : Alignment.centerLeft, child: cells[i]),
            );
            return c.width == null ? Expanded(flex: c.flex, child: cell) : SizedBox(width: c.width, child: cell);
          }(),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    // The border is drawn over the rows, so their fills don't cover its rounded corners.
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(z.radiusCard)),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(z.radiusCard),
        border: Border.all(color: z.divider),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: z.surfaceAlt,
            child: _line([for (final c in columns) Text(c.label, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted))], 40),
          ),
          for (final r in rows) ...[
            Divider(height: 1, thickness: 1, color: z.divider),
            Semantics(
              selected: r.selected,
              child: Material(
                color: r.selected ? z.primarySoft : z.surface,
                child: InkWell(key: r.key, onTap: r.onTap, child: _line(r.cells, 52)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A table cell: text with an optional muted second line.
class V31Cell extends StatelessWidget {
  const V31Cell(this.text, {super.key, this.sub, this.strong = false, this.subKey});
  final String text;
  final String? sub;
  final bool strong;
  final Key? subKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: (strong ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(color: z.ink)),
        if (sub != null) Text(sub!, key: subKey, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    );
  }
}

/// `V3/Toggle` row: label with the switch at the end; the whole row is the touch target.
class V31Toggle extends StatelessWidget {
  const V31Toggle({super.key, required this.label, required this.value, required this.onChanged, this.switchKey});
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Key? switchKey;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(child: Text(label, style: ZV31Text.body.copyWith(color: z.ink))),
              const SizedBox(width: 12),
              Switch(key: switchKey, value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

/// Caption above an outlined field.
class V31Labelled extends StatelessWidget {
  const V31Labelled(this.label, {super.key, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
          const SizedBox(height: 4),
          Semantics(label: label, child: child),
        ],
      ),
    );
  }
}

/// The 340 px panel of the frames: a scrolling body with [footer] kept at the bottom.
class V31Panel extends StatelessWidget {
  const V31Panel({super.key, required this.children, this.footer});
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: kCatalogPanelWidth,
    child: PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ),
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ],
      ),
    ),
  );
}
