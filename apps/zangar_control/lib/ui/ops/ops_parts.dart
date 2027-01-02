import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../localization/loc.dart';

/// Debounced server search field.
class OpsSearch extends StatefulWidget {
  const OpsSearch({super.key, required this.hint, required this.onChanged, this.initial});
  final String? initial;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<OpsSearch> createState() => _OpsSearchState();
}

class _OpsSearchState extends State<OpsSearch>
    with AutomaticKeepAliveClientMixin {
  Timer? _timer;

  /// Scrolled out of the list, the field must keep the text its query was built from.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return TextFormField(
      initialValue: widget.initial,
      maxLength: 120,
      onChanged: (v) {
        _timer?.cancel();
        _timer = Timer(
          const Duration(milliseconds: 350),
          () => widget.onChanged(v.trim()),
        );
      },
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search),
        isDense: true,
        counterText: '',
      ),
    );
  }
}

String opsDay(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Period filter chip; the server limits the finance period to 366 days.
class OpsPeriod extends StatelessWidget {
  const OpsPeriod({super.key, required this.range, required this.onChanged});
  final DateTimeRange? range;
  final ValueChanged<DateTimeRange?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = Loc.of(context);
    final r = range;
    return InputChip(
      key: const Key('ops-period'),
      avatar: const Icon(Icons.calendar_today_outlined, size: 16),
      label: Text(
        r == null ? l['op.period'] : '${opsDay(r.start)} – ${opsDay(r.end)}',
      ),
      deleteButtonTooltipMessage: l['op.periodClear'],
      onDeleted: r == null ? null : () => onChanged(null),
      onPressed: () async {
        final now = DateTime.now();
        final messenger = ScaffoldMessenger.of(context);
        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(now.year - 3),
          lastDate: DateTime(now.year + 1, 12, 31),
          initialDateRange: r,
        );
        if (picked == null) return;
        if (picked.duration.inDays > 365) {
          messenger.showSnackBar(SnackBar(content: Text(l['op.periodLimit'])));
          return;
        }
        onChanged(picked);
      },
    );
  }
}

/// Search taking the free width with dropdown filters beside it; stacked on a phone (refs 096, 181).
class FilterRow extends StatelessWidget {
  const FilterRow({super.key, required this.search, required this.filters});
  final Widget search;
  final List<Widget> filters;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final row = c.maxWidth >= 900 && MediaQuery.textScalerOf(context).scale(16) <= 20;
      return Wrap(
        spacing: ZSpace.sm,
        runSpacing: ZSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(width: row ? 360 : c.maxWidth, child: search),
          ...filters,
        ],
      );
    },
  );
}

/// Horizontally scrolling single-choice chips; a null value is «all».
class OpsChips extends StatelessWidget {
  const OpsChips({
    super.key,
    required this.keyPrefix,
    required this.options,
    required this.selected,
    required this.onSelected,
  });
  final String keyPrefix;
  final List<(String?, String)> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (value, label) in options)
          Padding(
            padding: const EdgeInsets.only(right: ZSpace.xs),
            child: ChoiceChip(
              key: Key('$keyPrefix-${value ?? 'all'}'),
              label: Text(label),
              selected: selected == value,
              onSelected: (_) => onSelected(value),
            ),
          ),
      ],
    ),
  );
}

/// Titled card of a detail page.
class OpsCard extends StatelessWidget {
  const OpsCard({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ZCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: ZSpace.sm),
        ...children,
      ],
    ),
  );
}

/// Label/value row.
Widget opsFact(BuildContext context, String label, String value) {
  final t = Theme.of(context).textTheme;
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: t.bodyMedium?.copyWith(
              color: ZangarColors.of(context).muted,
            ),
          ),
        ),
        const SizedBox(width: ZSpace.sm),
        Flexible(
          fit: FlexFit.tight,
          child: Text(
            value,
            style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    ),
  );
}

/// Title + amount on the first line, muted context lines below: the phone row of a ledger-like list.
class OpsRow extends StatelessWidget {
  const OpsRow({
    super.key,
    required this.title,
    required this.trailing,
    required this.lines,
    this.badge,
    this.onTap,
  });
  final String title;
  final String trailing;
  final List<String> lines;
  final Widget? badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final muted = ZangarColors.of(context).muted;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(title, style: t.titleSmall)),
                const SizedBox(width: ZSpace.sm),
                Text(
                  trailing,
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            for (final line in lines.where((x) => x.isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(line, style: t.bodySmall?.copyWith(color: muted)),
              ),
            if (badge != null)
              Padding(
                padding: const EdgeInsets.only(top: ZSpace.xs),
                child: badge,
              ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen detail page with a back arrow (references 031/033).
class OpsPage extends StatelessWidget {
  const OpsPage({super.key, required this.title, required this.child, this.maxWidth = 980});
  final String title;
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.sm,
              ZSpace.xs,
              ZSpace.md,
              0,
            ),
            child: Row(
              children: [
                IconButton(
                  key: const Key('ops-back'),
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: child,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Two columns on wide screens, one below 720 dp.
class OpsColumns extends StatelessWidget {
  const OpsColumns({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final two = c.maxWidth >= 720;
      final width = two ? (c.maxWidth - ZSpace.md) / 2 : c.maxWidth;
      return Wrap(
        spacing: ZSpace.md,
        runSpacing: ZSpace.md,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}
