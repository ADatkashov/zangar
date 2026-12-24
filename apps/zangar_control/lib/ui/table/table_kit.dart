import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'table_strings.dart';

/// Shared parts of the Control list screens (refs 096, 181, 129): a header-row table in a card, labelled
/// dropdown filters and a «1–10 of N» pager with page numbers.
bool wideTable(BuildContext context, double width) =>
    width >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20;

class ZColumn {
  const ZColumn(this.label, this.flex);
  final String label;
  final int flex;
}

class ZRow {
  const ZRow({required this.cells, this.key, this.onTap});
  final Key? key;
  final VoidCallback? onTap;
  final List<Widget> cells;
}

class ZTable extends StatelessWidget {
  const ZTable({super.key, required this.columns, required this.rows, this.bordered = true});

  /// False inside a [ListCard], which draws the frame itself.
  final bool bordered;
  final List<ZColumn> columns;
  final List<ZRow> rows;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget line(List<Widget> cells, {double vertical = 6}) => Padding(
      padding: EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: vertical),
      child: Row(
        children: [
          for (final (i, c) in cells.indexed)
            Expanded(
              flex: columns[i].flex,
              child: Padding(
                padding: const EdgeInsets.only(right: ZSpace.xs),
                child: Align(alignment: Alignment.centerLeft, child: c),
              ),
            ),
        ],
      ),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: bordered
          ? BoxDecoration(color: z.card, border: Border.all(color: z.outline), borderRadius: BorderRadius.circular(16))
          : const BoxDecoration(),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: z.primary.withValues(alpha: 0.06),
              child: line([
                for (final c in columns)
                  Text(
                    c.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
              ], vertical: 12),
            ),
            for (final r in rows) ...[
              Divider(height: 1, color: z.outline),
              InkWell(key: r.key, onTap: r.onTap, child: line(r.cells)),
            ],
          ],
        ),
      ),
    );
  }
}

/// One-line table text; [sub] is the muted second line.
class CellText extends StatelessWidget {
  const CellText(this.text, {super.key, this.sub, this.strong = false, this.color});
  final String text;
  final String? sub;
  final bool strong;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final main = Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: t.bodyMedium?.copyWith(fontWeight: strong ? FontWeight.w600 : null, color: color),
    );
    if (sub == null) return main;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        main,
        Text(
          sub!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
        ),
      ],
    );
  }
}

/// Outlined dropdown «label: value». A null value is «all»; items are keyed `<prefix>-<value|all>`.
class FilterMenu extends StatelessWidget {
  const FilterMenu({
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
    final z = ZangarColors.of(context);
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
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: z.card,
          border: Border.all(color: selected == null ? z.outline : z.primary),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                '$label: ${current.$2}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.expand_more, size: 18),
          ],
        ),
      ),
    );
  }
}

/// «1–10 of 248» with numbered pages (first, last and the neighbours of the current one) and an optional page size.
class NumberedPager extends StatelessWidget {
  const NumberedPager({
    super.key,
    required this.prefix,
    required this.page,
    required this.pageSize,
    required this.count,
    required this.total,
    required this.onPage,
    this.sizes = const [],
    this.onSize,
  });
  final String prefix;
  final int page;
  final int pageSize;
  final int count;
  final int total;
  final ValueChanged<int> onPage;
  final List<int> sizes;
  final ValueChanged<int>? onSize;

  static List<int?> pages(int current, int last) {
    final wanted = <int>{0, last, current - 1, current, current + 1}.where((p) => p >= 0 && p <= last).toList()..sort();
    return [
      for (final (i, p) in wanted.indexed) ...[if (i > 0 && p - wanted[i - 1] > 1) null, p],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = TableStrings.of(context);
    final z = ZangarColors.of(context);
    final small = Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted);
    final from = total == 0 ? 0 : page * pageSize + 1;
    final last = total == 0 ? 0 : (total - 1) ~/ pageSize;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: ZSpace.md,
        runSpacing: ZSpace.xs,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${s['shown']} $from–${page * pageSize + count} ${s['of']} $total',
                key: Key('$prefix-range'),
                style: small,
              ),
              if (onSize != null && sizes.isNotEmpty) ...[
                const SizedBox(width: ZSpace.md),
                Text(s['perPage'], style: small),
                const SizedBox(width: ZSpace.xs),
                DropdownButton<int>(
                  key: Key('$prefix-size'),
                  value: pageSize,
                  underline: const SizedBox.shrink(),
                  style: Theme.of(context).textTheme.bodyMedium,
                  items: [for (final n in sizes) DropdownMenuItem(value: n, child: Text('$n'))],
                  onChanged: (v) {
                    if (v != null) onSize!(v);
                  },
                ),
              ],
            ],
          ),
          if (last > 0)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  key: Key('$prefix-prev'),
                  tooltip: s['prev'],
                  onPressed: page == 0 ? null : () => onPage(page - 1),
                  icon: const Icon(Icons.chevron_left),
                ),
                for (final p in pages(page, last))
                  if (p == null)
                    Text('…', style: small)
                  else if (p == page)
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(8)),
                      child: Text('${p + 1}', style: TextStyle(color: Theme.of(context).colorScheme.onPrimary)),
                    )
                  else
                    TextButton(key: Key('$prefix-page-${p + 1}'), onPressed: () => onPage(p), child: Text('${p + 1}')),
                IconButton(
                  key: Key('$prefix-next'),
                  tooltip: s['next'],
                  onPressed: page >= last ? null : () => onPage(page + 1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// The card around filters, table and pager. Below the table width it draws nothing but keeps the same tree, so a
/// resize never loses the typed search.
class ListCard extends StatelessWidget {
  const ListCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = wideTable(context, bounds.maxWidth);
        return DecoratedBox(
          decoration: wide
              ? BoxDecoration(color: z.card, border: Border.all(color: z.outline), borderRadius: BorderRadius.circular(16))
              : const BoxDecoration(),
          child: Padding(padding: EdgeInsets.all(wide ? ZSpace.md : 0), child: child),
        );
      },
    );
  }
}

/// The «⋮» of a row. Its only entry opens the record: the lists have no other row actions.
class RowMenu extends StatelessWidget {
  const RowMenu({super.key, required this.id, required this.onOpen});
  final String id;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final s = TableStrings.of(context);
    return PopupMenuButton<void>(
      key: Key(id),
      tooltip: s['actions'],
      itemBuilder: (_) => [PopupMenuItem(onTap: onOpen, child: Text(s['view']))],
    );
  }
}
