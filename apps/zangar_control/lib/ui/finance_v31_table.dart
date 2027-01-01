import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'localization/loc.dart';
import 'ops/ops_parts.dart' show opsDay;

/// Tables, list cards and filter pills of the finance and analytics screens.

/// A table column: [width] fixes it in pixels, else it takes [flex] of the rest. [end] aligns numbers right.
class V31Column {
  const V31Column(this.label, {this.width, this.flex = 1, this.end = false});
  final String label;
  final double? width;
  final int flex;
  final bool end;
}

class V31Row {
  const V31Row({required this.cells, this.key, this.onTap, this.selected = false});
  final Key? key;
  final VoidCallback? onTap;
  final bool selected;
  final List<Widget> cells;
}

/// The V3.1 table: a muted 40 px head and 52 px rows between dividers, in one bordered card.
class V31Table extends StatelessWidget {
  const V31Table({super.key, required this.columns, required this.rows});
  final List<V31Column> columns;
  final List<V31Row> rows;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    Widget line(List<Widget> cells, double height) => ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Row(
        children: [
          for (final (i, cell) in cells.indexed)
            _cell(
              columns[i],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Align(
                  alignment: columns[i].end ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: cell,
                ),
              ),
            ),
        ],
      ),
    );
    final radius = BorderRadius.circular(z.radiusCard);
    return Container(
      clipBehavior: Clip.antiAlias,
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: z.divider),
      ),
      decoration: BoxDecoration(color: z.surface, borderRadius: radius),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: z.surfaceAlt,
              child: line([
                for (final c in columns) Text(c.label, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
              ], 40),
            ),
            for (final r in rows) ...[
              Divider(height: 1, color: z.divider),
              Ink(
                color: r.selected ? z.primarySoft : null,
                child: InkWell(key: r.key, onTap: r.onTap, child: line(r.cells, 52)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Widget _cell(V31Column c, Widget child) =>
      c.width == null ? Expanded(flex: c.flex, child: child) : SizedBox(width: c.width, child: child);
}

/// Body text of a table cell, with an optional muted second line.
class V31Cell extends StatelessWidget {
  const V31Cell(this.text, {super.key, this.sub, this.strong = false});
  final String text;
  final String? sub;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final main = Text(text, style: (strong ? ZV31Text.bodyStrong : ZV31Text.body).copyWith(color: z.ink));
    final second = sub;
    if (second == null || second.isEmpty) return main;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        main,
        Text(second, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    );
  }
}

/// A row of a list on a phone, where a table does not fit.
class V31ListCard extends StatelessWidget {
  const V31ListCard({super.key, required this.title, this.trailing, required this.lines, this.tag, this.onTap});
  final String title;
  final String? trailing;
  final List<String> lines;
  final Widget? tag;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(z.radiusCard),
          side: BorderSide(color: z.divider),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(z.radiusCard),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(title, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 12),
                      Text(trailing!, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                    ],
                  ],
                ),
                for (final line in lines.where((x) => x.isNotEmpty))
                  Padding(padding: const EdgeInsets.only(top: 2), child: Text(line, style: ZV31Text.caption.copyWith(color: z.inkMuted))),
                if (tag != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(alignment: AlignmentDirectional.centerStart, child: tag),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `V3/FilterChip` as a dropdown. A null value is «all» and shows [allLabel]; a chosen value shows «label: value».
/// Items are keyed `<prefix>-<value|all>`.
class V31FilterMenu extends StatelessWidget {
  const V31FilterMenu({
    super.key,
    required this.prefix,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });
  final String prefix;
  final String label;
  final List<(String?, String)> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final current = options.firstWhere((o) => o.$1 == selected, orElse: () => options.first);
    return PopupMenuButton<String>(
      key: Key('$prefix-menu'),
      tooltip: '$label · ${current.$2}',
      initialValue: selected ?? '',
      onSelected: (v) => onSelected(v.isEmpty ? null : v),
      itemBuilder: (_) => [
        for (final (value, text) in options)
          PopupMenuItem(key: Key('$prefix-${value ?? 'all'}'), value: value ?? '', child: Text(text)),
      ],
      child: V31FilterPill(label: selected == null ? current.$2 : '$label: ${current.$2}', active: selected != null),
    );
  }
}

/// The 36 px pill of a filter, in a 48 px target.
class V31FilterPill extends StatelessWidget {
  const V31FilterPill({super.key, required this.label, required this.active, this.icon = ZV31Glyph.chevronDown});
  final String label;
  final bool active;
  final ZV31Glyph icon;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
          decoration: BoxDecoration(
            color: active ? z.primarySoft : z.surface,
            borderRadius: BorderRadius.circular(z.radiusChip),
            border: Border.all(color: active ? z.primary : z.controlBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(label, style: ZV31Text.label.copyWith(color: active ? z.onPrimarySoft : z.ink)),
              ),
              const SizedBox(width: 6),
              ZV31Icon(icon, size: 16, color: z.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// The period filter as a V3.1 pill. The picker and the one-year limit are those of `OpsPeriod`.
class V31Period extends StatelessWidget {
  const V31Period({super.key, required this.range, required this.onChanged});
  final DateTimeRange? range;
  final ValueChanged<DateTimeRange?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final l = Loc.of(context);
    final now = DateTime.now();
    final messenger = ScaffoldMessenger.of(context);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: range,
    );
    if (picked == null) return;
    if (picked.duration.inDays > 365) {
      messenger.showSnackBar(SnackBar(content: Text(l['op.periodLimit'])));
      return;
    }
    onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final r = range;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: InkWell(
            key: const Key('ops-period'),
            borderRadius: BorderRadius.circular(ZV31.of(context).radiusChip),
            onTap: () => _pick(context),
            child: V31FilterPill(
              label: r == null ? l['op.period'] : '${opsDay(r.start)} – ${opsDay(r.end)}',
              active: r != null,
            ),
          ),
        ),
        if (r != null)
          IconButton(
            tooltip: l['op.periodClear'],
            onPressed: () => onChanged(null),
            icon: ZV31Icon(ZV31Glyph.close, size: 18, color: ZV31.of(context).inkMuted),
          ),
      ],
    );
  }
}
