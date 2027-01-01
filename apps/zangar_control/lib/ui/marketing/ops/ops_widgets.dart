import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../localization/loc.dart';
import '../../section_layout.dart';
import '../phone/phone_parts.dart';

typedef OpsColumn = ({String title, int flex});

/// One row of [OpsTable]: cells follow the columns, [action] is an optional trailing control.
typedef OpsRow = ({String key, List<Widget> cells, Widget? action, VoidCallback? onTap});

/// Readable columns on wide screens, labelled cards on narrow ones or large text.
class OpsTable extends StatelessWidget {
  const OpsTable({super.key, required this.columns, required this.rows, this.actionWidth = 0});
  final List<OpsColumn> columns;
  final List<OpsRow> rows;
  final double actionWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final wide = bounds.maxWidth >= 720 && MediaQuery.textScalerOf(context).scale(16) <= 20;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: wide ? _wide(context) : _narrow(context));
    },
  );

  List<Widget> _wide(BuildContext context) {
    final head = Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted, fontWeight: FontWeight.w600);
    Widget cell(int flex, Widget child) => Expanded(
      flex: flex,
      child: Padding(padding: const EdgeInsets.only(right: ZSpace.sm), child: Align(alignment: Alignment.centerLeft, child: child)),
    );
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.xs),
        child: Row(children: [
          for (final c in columns) cell(c.flex, Text(c.title, style: head)),
          if (actionWidth > 0) SizedBox(width: actionWidth),
        ]),
      ),
      const Divider(height: 1),
      for (final row in rows) ...[
        InkWell(
          key: Key(row.key),
          onTap: row.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
            child: Row(children: [
              for (final (i, c) in columns.indexed) cell(c.flex, row.cells[i]),
              if (actionWidth > 0) SizedBox(width: actionWidth, child: Align(alignment: Alignment.centerRight, child: row.action)),
            ]),
          ),
        ),
        const Divider(height: 1),
      ],
    ];
  }

  List<Widget> _narrow(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted);
    return [
      for (final row in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: ZSpace.sm),
          child: ZCard(
            key: Key(row.key),
            onTap: row.onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                row.cells.first,
                for (var i = 1; i < columns.length; i++)
                  MergeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(flex: 2, child: Text(columns[i].title, style: muted)),
                        Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: row.cells[i])),
                      ]),
                    ),
                  ),
                if (row.action != null) Align(alignment: Alignment.centerRight, child: row.action),
              ],
            ),
          ),
        ),
    ];
  }
}

/// Section title inside a scrolling page, announced as a heading.
class OpsTitle extends StatelessWidget {
  const OpsTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.only(top: ZSpace.md, bottom: ZSpace.xs),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
    ),
  );
}

/// Muted explanatory line.
class OpsNote extends StatelessWidget {
  const OpsNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
  );
}

class OpsEmpty extends StatelessWidget {
  const OpsEmpty({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => SizedBox(height: 180, child: ZEmptyState(title: title));
}

/// Single-choice chips; an empty key means «all».
class OpsChips extends StatelessWidget {
  const OpsChips({super.key, required this.prefix, required this.values, required this.selected, required this.onSelected});
  final String prefix;
  final Map<String, String> values;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: ZSpace.xs,
    runSpacing: ZSpace.xs,
    children: [
      for (final e in values.entries)
        ChoiceChip(
          key: Key('$prefix-${e.key.isEmpty ? 'all' : e.key}'),
          label: Text(e.value),
          selected: selected == e.key,
          onSelected: (_) => onSelected(e.key),
        ),
    ],
  );
}

/// Previous/next month around its name.
class OpsMonthBar extends StatelessWidget {
  const OpsMonthBar({super.key, required this.prefix, required this.month, required this.onChanged});
  final String prefix;
  final DateTime month;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(
        key: Key('$prefix-prev'),
        tooltip: l['mo.prevMonth'],
        onPressed: () => onChanged(DateTime(month.year, month.month - 1)),
        icon: const Icon(Icons.chevron_left),
      ),
      Text('${l['mo.month.${month.month}']} ${month.year}', key: Key('$prefix-month'), style: Theme.of(context).textTheme.titleSmall),
      IconButton(
        key: Key('$prefix-next'),
        tooltip: l['mo.nextMonth'],
        onPressed: () => onChanged(DateTime(month.year, month.month + 1)),
        icon: const Icon(Icons.chevron_right),
      ),
    ]);
  }
}

/// A link the app cannot open itself (no launcher dependency): selectable text with a copy button.
class OpsLink extends StatelessWidget {
  const OpsLink(this.url, {super.key});
  final String url;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Flexible(child: SelectableText(url, style: TextStyle(color: Theme.of(context).colorScheme.primary))),
      IconButton(
        tooltip: l['mo.copyLink'],
        icon: const Icon(Icons.copy, size: 18),
        onPressed: () async {
          final messenger = ScaffoldMessenger.maybeOf(context);
          await Clipboard.setData(ClipboardData(text: url));
          messenger?.showSnackBar(SnackBar(content: Text(l['mo.copied'])));
        },
      ),
    ]);
  }
}

/// Pushed marketing page: its own app bar, content capped to a readable width.
class OpsPage extends StatelessWidget {
  const OpsPage({super.key, required this.title, required this.body, this.phoneBackKey});
  final String title;
  final Widget body;

  /// Set on a page drawn to the V3.1 phone frames: a phone then gets their back bar.
  final Key? phoneBackKey;

  @override
  Widget build(BuildContext context) => phoneBackKey != null && marketingPhone(context)
      ? PhonePage(title: title, backKey: phoneBackKey!, child: body)
      : Scaffold(
          appBar: AppBar(title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis)),
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: kCompactWidth), child: body),
            ),
          ),
        );
}
