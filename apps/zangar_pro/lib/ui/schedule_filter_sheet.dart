import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'schedule_widgets.dart' show ScheduleTheme;
import 'strings.dart';

/// What the history filter sheet sets.
class ScheduleOrder {
  const ScheduleOrder({this.period = 'all', this.byStatus = false});

  /// all | today | tomorrow | week.
  final String period;
  final bool byStatus;
}

Future<ScheduleOrder?> showScheduleFilter(BuildContext context, ScheduleOrder initial) =>
    showModalBottomSheet<ScheduleOrder>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => ScheduleTheme(child: _FilterSheet(initial: initial)),
    );

/// `V3/Chip`: one choice of a row of choices, 48 px high.
class ScheduleChoice extends StatelessWidget {
  const ScheduleChoice({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final radius = BorderRadius.circular(z.radiusControl);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? z.primarySoft : z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? z.primary : z.controlBorder),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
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

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});
  final ScheduleOrder initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String _period = widget.initial.period;
  late bool _byStatus = widget.initial.byStatus;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    Widget caption(String key) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Semantics(header: true, child: Text(s[key], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted))),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(s['scheduleFilter'], style: ZV31Text.title.copyWith(color: z.ink)),
                ),
              ),
              IconButton(
                key: const Key('filter-close'),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
                style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, fixedSize: const Size(48, 48)),
                icon: Semantics(
                  label: MaterialLocalizations.of(context).closeButtonTooltip,
                  child: ZV31Icon(ZV31Glyph.close, size: 20, color: z.ink),
                ),
              ),
            ],
          ),
          caption('filterPeriod'),
          Wrap(
            spacing: 8,
            runSpacing: 12,
            children: [
              for (final (value, label) in const [
                ('today', 'periodToday'),
                ('tomorrow', 'periodTomorrow'),
                ('week', 'periodWeek'),
                ('all', 'periodAll'),
              ])
                ScheduleChoice(
                  key: Key('filter-period-$value'),
                  label: s[label],
                  selected: _period == value,
                  onTap: () => setState(() => _period = value),
                ),
            ],
          ),
          caption('filterSort'),
          Wrap(
            spacing: 8,
            runSpacing: 12,
            children: [
              for (final (value, key, label) in const [
                (false, 'filter-sort-time', 'scheduleSortTime'),
                (true, 'filter-sort-status', 'scheduleSortStatus'),
              ])
                ScheduleChoice(
                  key: Key(key),
                  label: s[label],
                  selected: _byStatus == value,
                  onTap: () => setState(() => _byStatus = value),
                ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('filter-apply'),
            onPressed: () => Navigator.of(context).pop(ScheduleOrder(period: _period, byStatus: _byStatus)),
            child: Text(s['apply']),
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('filter-reset'),
            onPressed: () => Navigator.of(context).pop(const ScheduleOrder()),
            child: Text(s['reset']),
          ),
        ],
      ),
    );
  }
}
