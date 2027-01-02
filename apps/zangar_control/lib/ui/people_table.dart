import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'people_v31.dart';

/// A table column: a fixed [width], or a share [flex] of the rest.
typedef PColumn = ({String label, double? width, int flex});

PColumn pFixed(String label, double width) => (label: label, width: width, flex: 0);
PColumn pFlex(String label, [int flex = 1]) => (label: label, width: null, flex: flex);

/// One row: [cells] follow the columns; [narrow] is the stacked form used when the columns do not fit.
typedef PRow = ({Key? key, VoidCallback? onTap, bool selected, List<Widget> cells, Widget narrow});

/// The bordered table of the frames: tinted head, 52 px rows split by dividers.
class PTable extends StatelessWidget {
  const PTable({super.key, required this.columns, required this.rows, this.minWidth = 640});
  final List<PColumn> columns;
  final List<PRow> rows;

  /// Below this width rows are stacked.
  final double minWidth;

  Widget _cells(List<Widget> cells, double height) => Row(
    children: [
      for (var i = 0; i < columns.length; i++)
        () {
          final cell = ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Align(alignment: Alignment.centerLeft, heightFactor: 1, child: cells[i]),
            ),
          );
          final width = columns[i].width;
          return width == null ? Expanded(flex: columns[i].flex, child: cell) : SizedBox(width: width, child: cell);
        }(),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return PCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: LayoutBuilder(
        builder: (context, bounds) {
          final wide = bounds.maxWidth >= minWidth && MediaQuery.textScalerOf(context).scale(16) <= 20;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (wide) ...[
                ColoredBox(
                  color: z.surfaceAlt,
                  child: _cells([
                    for (final c in columns) Text(c.label, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
                  ], 40),
                ),
                const Divider(height: 1),
              ],
              for (final (i, row) in rows.indexed) ...[
                if (i > 0) const Divider(height: 1),
                Semantics(
                  selected: row.selected,
                  child: Ink(
                    color: row.selected ? z.primarySoft : null,
                    child: InkWell(
                      key: row.key,
                      onTap: row.onTap,
                      child: DefaultTextStyle.merge(
                        style: ZV31Text.body.copyWith(color: z.ink),
                        child: wide
                            ? _cells(row.cells, 52)
                            : Padding(padding: const EdgeInsets.all(12), child: row.narrow),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Stacked row of a narrow table: title, caption lines and a trailing tag.
class PNarrowRow extends StatelessWidget {
  const PNarrowRow({super.key, required this.title, this.lines = const [], this.trailing});
  final Widget title;
  final List<String> lines;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DefaultTextStyle.merge(style: ZV31Text.bodyStrong, child: title),
        for (final line in lines) Text(line, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        if (trailing != null) Padding(padding: const EdgeInsets.only(top: 6), child: trailing),
      ],
    );
  }
}

/// Two-line title cell: strong line over a caption.
class PTitleCell extends StatelessWidget {
  const PTitleCell({super.key, required this.title, this.caption});
  final Widget title;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        DefaultTextStyle.merge(style: ZV31Text.bodyStrong, child: title),
        if (caption != null) Text(caption!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    );
  }
}
