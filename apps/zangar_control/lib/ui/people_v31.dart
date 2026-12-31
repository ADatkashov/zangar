import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/shell_layout.dart';
import 'control_theme.dart';
import 'strings.dart';

// V3.1 building blocks of the client and company screens (Figma `V3/Chip`, `V3/FilterChip`, `V3/StatusTag`,
// `V3/KPI`, `V3/TableCell`, `V3/SummaryLine`, side panel).

/// Puts [builder] under the V3.1 work theme when the surrounding app does not already carry it.
class PeopleTheme extends StatelessWidget {
  const PeopleTheme({super.key, required this.builder});
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final child = Builder(builder: builder);
    return theme.extension<ZV31>() != null ? child : Theme(data: controlTheme(theme), child: child);
  }
}

/// Width from which a list shows its 360 px side panel: the content column of the 1440 px frame.
const sidePanelFrom = 1180.0;

/// The desktop composition of the frames: inside the shell (which shows the title) and wide enough.
bool isFramed(BuildContext context, double width) =>
    ShellTitle.above(context) && width >= 860 && MediaQuery.textScalerOf(context).scale(16) <= 20;

/// Day and short month, with the year only when it is not the current one.
String shortDate(String lang, DateTime? value) {
  if (value == null) return '—';
  final t = value.toLocal();
  final month = (lang == 'kk' ? monthsKk : lang == 'en' ? monthsEn : monthsRu)[t.month - 1];
  return t.year == DateTime.now().year ? '${t.day} $month' : '${t.day} $month ${t.year}';
}

/// `a1f4…92c0`
String maskedId(String id) => id.length > 10 ? '${id.substring(0, 4)}…${id.substring(id.length - 4)}' : id;

String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final first = parts.first.characters.first;
  return (parts.length > 1 ? first + parts[1].characters.first : first).toUpperCase();
}

class PAvatar extends StatelessWidget {
  const PAvatar({super.key, required this.name, this.size = 56});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: z.primarySoft, shape: BoxShape.circle),
        child: Text(
          initials(name),
          textScaler: TextScaler.noScaling,
          style: (size >= 48 ? ZV31Text.subtitle : ZV31Text.captionStrong).copyWith(color: z.onPrimarySoft),
        ),
      ),
    );
  }
}

/// 40 px choice chip with a 48 px touch target; the selected one adds a border and a tint.
class PChip extends StatelessWidget {
  const PChip({super.key, required this.label, required this.selected, required this.onTap});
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
                  Text(label, style: ZV31Text.label.copyWith(color: selected ? z.onPrimarySoft : z.ink)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Filter pill that opens a menu; an active filter shows its value in place of the label.
class PFilterChip extends StatelessWidget {
  const PFilterChip({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onSelected,
    this.neutral,
  });
  final String label;
  final String value;

  /// Value to label.
  final Map<String, String> options;
  final ValueChanged<String> onSelected;

  /// The "no filter" value, shown as [label].
  final String? neutral;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final active = value != neutral;
    final text = active ? options[value] ?? label : label;
    return PopupMenuButton<String>(
      tooltip: '$label · ${options[value] ?? ''}',
      initialValue: value,
      onSelected: onSelected,
      itemBuilder: (_) => [for (final e in options.entries) PopupMenuItem(value: e.key, child: Text(e.value))],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Align(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.only(left: 12, right: 10, top: 6, bottom: 6),
            decoration: BoxDecoration(
              color: active ? z.primarySoft : z.surface,
              borderRadius: BorderRadius.circular(z.radiusChip),
              border: Border.all(color: active ? z.primary : z.controlBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    text,
                    overflow: TextOverflow.ellipsis,
                    style: ZV31Text.label.copyWith(color: active ? z.onPrimarySoft : z.ink),
                  ),
                ),
                const SizedBox(width: 6),
                ZV31Icon(ZV31Glyph.chevronDown, size: 16, color: active ? z.onPrimarySoft : z.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum PTone { success, warning, danger, neutral }

/// `V3/StatusTag`: tint, icon and word.
class PTag extends StatelessWidget {
  const PTag({super.key, required this.tone, required this.label});
  final PTone tone;
  final String label;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final (bg, fg, icon) = switch (tone) {
      PTone.success => (z.successBg, z.successFg, Icons.check_circle_outline),
      PTone.warning => (z.warningBg, z.warningFg, Icons.schedule),
      PTone.danger => (z.dangerBg, z.dangerFg, Icons.error_outline),
      PTone.neutral => (z.surfaceAlt, z.inkMuted, Icons.schedule),
    };
    return Container(
      padding: const EdgeInsets.only(left: 8, right: 10, top: 4, bottom: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(z.radiusTag)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Flexible(child: Text(label, style: ZV31Text.microStrong.copyWith(color: fg))),
        ],
      ),
    );
  }
}

/// A bordered V3.1 card.
class PCard extends StatelessWidget {
  const PCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.clip = false});
  final Widget child;
  final EdgeInsets padding;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Container(
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        color: z.surface,
        borderRadius: BorderRadius.circular(z.radiusCard),
        border: Border.all(color: z.divider),
      ),
      padding: padding,
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

/// `V3/KPI`: caption over a large value.
class PKpi extends StatelessWidget {
  const PKpi({super.key, required this.label, required this.value, this.hint});
  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return PCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: muted),
          const SizedBox(height: 2),
          Text(value, style: ZV31Text.headline.copyWith(color: z.ink)),
          if (hint != null) Text(hint!, style: muted),
        ],
      ),
    );
  }
}

/// KPI tiles in one row, or two per row when narrow. Large text scrolls them sideways.
class PKpiRow extends StatelessWidget {
  const PKpiRow({super.key, required this.tiles});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(16) > 22) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final tile in tiles)
              Padding(padding: const EdgeInsets.only(right: 12), child: SizedBox(width: 200, child: tile)),
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        final columns = bounds.maxWidth >= 560 ? tiles.length : 2;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var row = 0; row < tiles.length; row += columns) ...[
              if (row > 0) const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = row; i < row + columns && i < tiles.length; i++) ...[
                      if (i > row) const SizedBox(width: 12),
                      Expanded(child: tiles[i]),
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
}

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

/// `V3/SummaryLine`: muted label, strong value at the end.
class PLine extends StatelessWidget {
  const PLine(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 16,
        runSpacing: 4,
        children: [
          Text(label, style: ZV31Text.body.copyWith(color: z.inkMuted)),
          Text(value, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
        ],
      ),
    );
  }
}

/// Soft danger action ("block").
ButtonStyle dangerSoftButton(BuildContext context) {
  final z = ZV31.of(context);
  return ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
    backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? z.disabledBg : z.dangerBg),
    foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? z.disabledInk : z.dangerFg),
  );
}

/// 48 px outlined secondary action.
ButtonStyle outlineButton(BuildContext context) {
  final z = ZV31.of(context);
  return ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
    foregroundColor: WidgetStatePropertyAll(z.ink),
    side: WidgetStatePropertyAll(BorderSide(color: z.controlBorder)),
  );
}

/// Filled 56 px search field on the tinted surface.
class PSearch extends StatelessWidget {
  const PSearch({super.key, required this.controller, required this.hint, required this.onChanged, this.maxLength});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(z.radiusControl),
      borderSide: BorderSide(color: color, width: width),
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      maxLength: maxLength,
      style: ZV31Text.body.copyWith(color: z.ink),
      decoration: InputDecoration(
        counterText: '',
        hintText: hint,
        hintStyle: ZV31Text.body.copyWith(color: z.inkMuted),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 16, right: 12),
          child: ZV31Icon(ZV31Glyph.search, size: 22, color: z.ink),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 50, minHeight: 22),
        fillColor: z.surfaceAlt,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        enabledBorder: border(Colors.transparent),
        focusedBorder: border(z.primary, 2),
      ),
    );
  }
}

/// The 360 px detail column beside a list: scrolls, with [footer] kept at the bottom.
class PSidePanel extends StatelessWidget {
  const PSidePanel({super.key, required this.children, this.footer});
  final List<Widget> children;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 360,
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
