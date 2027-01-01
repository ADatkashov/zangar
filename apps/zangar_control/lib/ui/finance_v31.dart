import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'control_theme.dart';
import 'localization/loc.dart';
import 'ops/ops_parts.dart' show opsDay;
import 'section_layout.dart';

/// V3.1 parts of the finance and analytics screens (frames 127:247052..250604 and 127:247142).

/// The side padding of a screen body: 24 on a desktop window, 16 below it.
double v31Gutter(BuildContext context) => isCompactWidth(context) ? 16 : 24;

/// Screens built outside the Control theme (tests) still get the V3.1 colour and radius roles; the app's own theme
/// already carries them.
class V31Surface extends StatelessWidget {
  const V31Surface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.extension<ZV31>() != null) return child;
    return Theme(
      data: theme.copyWith(extensions: [...theme.extensions.values, controlTheme(theme).extension<ZV31>()!]),
      child: child,
    );
  }
}

/// `V3/Chip`: 40 px pill inside a 48 px touch target; the selected one has a tint and a 1.5 px border.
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
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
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

/// The section tabs: one scrolling row of chips, with the "more" hint on narrow screens.
class V31Chips extends StatelessWidget {
  const V31Chips({super.key, required this.chips, this.trailing = const []});
  final List<Widget> chips;

  /// Screen actions at the end of the row (wide layout).
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      v31Gutter(context) - 16,
      isCompactWidth(context) ? 8 : 20,
      trailing.isEmpty ? 0 : v31Gutter(context),
      0,
    ),
    child: Row(
      children: [
        Expanded(
          child: ScrollableTabs(
            children: [
              for (final (i, chip) in chips.indexed)
                Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
                  child: chip,
                ),
            ],
          ),
        ),
        ...trailing,
      ],
    ),
  );
}

/// `V3/KPI`: muted caption over a headline number.
class V31Kpi extends StatelessWidget {
  const V31Kpi({super.key, required this.label, required this.value, this.danger = false});
  final String label;
  final String value;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: z.surface,
        borderRadius: BorderRadius.circular(z.radiusCard),
        border: Border.all(color: z.divider),
      ),
      child: Semantics(
        container: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(value, maxLines: 1, style: ZV31Text.headline.copyWith(color: danger ? z.dangerFg : z.ink)),
            ),
          ],
        ),
      ),
    );
  }
}

/// KPI tiles: one row when each gets at least 150 px, else two (or three) to a row.
class V31KpiRow extends StatelessWidget {
  const V31KpiRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final fits = c.maxWidth >= children.length * 150 * scale;
      final columns = fits ? children.length : (c.maxWidth >= 480 ? 3 : 2);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var row = 0; row < children.length; row += columns) ...[
            if (row > 0) const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = row; i < row + columns && i < children.length; i++) ...[
                    if (i > row) const SizedBox(width: 12),
                    Expanded(child: children[i]),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// `V3/Banner`: the tinted notice strip.
class V31Banner extends StatelessWidget {
  const V31Banner({super.key, required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: z.primarySoft, borderRadius: BorderRadius.circular(z.radiusControl)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ZV31Icon(ZV31Glyph.info, size: 20, color: z.onPrimarySoft),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ZV31Text.captionStrong.copyWith(color: z.onPrimarySoft)),
                const SizedBox(height: 2),
                Text(body, style: ZV31Text.caption.copyWith(color: z.onPrimarySoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A bordered surface with an optional title.
class V31Card extends StatelessWidget {
  const V31Card({super.key, this.title, required this.child});
  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: z.surface,
        borderRadius: BorderRadius.circular(z.radiusCard),
        border: Border.all(color: z.divider),
      ),
      child: title == null
          ? child
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  header: true,
                  child: Text(title!, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                ),
                const SizedBox(height: 12),
                child,
              ],
            ),
    );
  }
}

/// A muted caption line under or over a table.
class V31Note extends StatelessWidget {
  const V31Note(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted));
}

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
                  Padding(padding: const EdgeInsets.only(top: 2), child: V31Note(line)),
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

/// Vertical day bars with the value over each and the day under it.
class V31DayBars extends StatelessWidget {
  const V31DayBars({
    super.key,
    required this.values,
    required this.valueLabels,
    required this.dayLabels,
    required this.semantics,
    this.barWidth,
  });
  final List<num> values;
  final List<String> valueLabels;
  final List<String> dayLabels;
  final String semantics;

  /// Null fills the slot, else a narrow centred bar.
  final double? barWidth;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final peak = values.fold<num>(0, (a, b) => a > b ? a : b);
    Widget fit(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, style: style),
    );
    return Semantics(
      label: semantics,
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    fit(valueLabels[i], ZV31Text.micro.copyWith(color: z.inkMuted)),
                    const SizedBox(height: 4),
                    Container(
                      width: barWidth ?? double.infinity,
                      height: peak <= 0 ? 4 : 4 + 140 * values[i] / peak,
                      decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(z.radiusChip)),
                    ),
                    const SizedBox(height: 6),
                    fit(dayLabels[i], ZV31Text.micro.copyWith(color: z.inkMuted)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A label, a proportional bar and the count.
class V31BarLine extends StatelessWidget {
  const V31BarLine({super.key, required this.label, required this.count, required this.max});
  final String label;
  final int count;
  final int max;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final share = max <= 0 ? 0.0 : (count / max).clamp(0.0, 1.0);
    return Semantics(
      label: '$label, $count',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Text(label, style: ZV31Text.body.copyWith(color: z.ink)),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(z.radiusFull),
                child: LinearProgressIndicator(
                  value: share,
                  minHeight: 10,
                  color: z.primary,
                  backgroundColor: z.surfaceAlt,
                ),
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 36),
              child: Text('$count', style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two cards side by side on a wide body, stacked below it.
class V31Pair extends StatelessWidget {
  const V31Pair({super.key, required this.first, required this.second});
  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => c.maxWidth >= 760
        ? IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: first),
                const SizedBox(width: 16),
                Expanded(child: second),
              ],
            ),
          )
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [first, const SizedBox(height: 16), second]),
  );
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
