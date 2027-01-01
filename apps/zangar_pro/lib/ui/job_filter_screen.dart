import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/job_filter.dart';
import 'job_list.dart' show ProChip;
import 'strings.dart';

/// The filter of the Orders tab: a bottom sheet with the period and the order of the list. The status is chosen by the
/// segment chips behind it; the search text stays in the search field. Returns null when closed without a choice.
Future<JobFilter?> showJobFilterSheet(BuildContext context, JobFilter initial) {
  final s = Strings.of(context);
  return showZV31Sheet<JobFilter>(
    context,
    header: ZV31SheetHeader(title: s['filterTitle'], closeLabel: s['close']),
    children: (_) => [_JobFilterBody(initial)],
  );
}

class _JobFilterBody extends StatefulWidget {
  const _JobFilterBody(this.initial);
  final JobFilter initial;

  @override
  State<_JobFilterBody> createState() => _JobFilterBodyState();
}

class _JobFilterBodyState extends State<_JobFilterBody> {
  late String _period = widget.initial.period;
  late String _sort = widget.initial.sort;

  Widget _section(String title, List<Widget> chips) {
    final z = ZV31.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(title, style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
        Wrap(spacing: 8, runSpacing: 4, children: chips),
      ],
    );
  }

  Widget _chip(Key key, String label, bool selected, VoidCallback onTap) =>
      ProChip(key: key, padding: 16, selected: selected, onTap: () => setState(onTap), child: Text(label));

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final query = widget.initial.query;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _section(s['filterPeriod'], [
          for (final (value, labelKey) in const [('today', 'periodToday'), ('tomorrow', 'periodTomorrow'), ('week', 'periodWeek'), ('all', 'periodAll')])
            _chip(Key('period-$value'), s[labelKey], _period == value, () => _period = value),
        ]),
        _section(s['filterSort'], [
          for (final (value, labelKey) in const [('time', 'filterByTime'), ('default', 'filterByStatus')])
            _chip(Key('filter-sort-$value'), s[labelKey], _sort == value, () => _sort = value),
        ]),
        FilledButton(
          key: const Key('filter-apply'),
          onPressed: () => Navigator.pop(context, JobFilter(query: query, period: _period, sort: _sort)),
          child: Text(s['apply']),
        ),
        TextButton(
          key: const Key('filter-reset'),
          onPressed: () => Navigator.pop(context, JobFilter(query: query)),
          child: Text(s['reset']),
        ),
      ],
    );
  }
}
