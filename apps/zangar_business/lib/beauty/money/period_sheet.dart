import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';

/// Picks a date range: two fields over one calendar, as in the period reference.
Future<DateTimeRange?> showPeriodSheet(BuildContext context, DateTimeRange initial) => showModalBottomSheet<DateTimeRange>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PeriodSheet(initial),
    );

class _PeriodSheet extends StatefulWidget {
  const _PeriodSheet(this.initial);
  final DateTimeRange initial;

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  late DateTime _from = widget.initial.start;
  late DateTime _to = widget.initial.end;
  bool _end = false;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    final z = ZangarColors.of(context);
    Widget field(bool end) => Expanded(
          child: InkWell(
            key: Key(end ? 'period-to' : 'period-from'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _end = end),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: s[end ? 'periodTo' : 'periodFrom'],
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: _end == end ? scheme.primary : z.outline, width: _end == end ? 2 : 1)),
              ),
              child: Text(day(context, end ? _to : _from)),
            ),
          ),
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s['period'], style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Row(children: [field(false), const SizedBox(width: ZSpace.sm), field(true)]),
          CalendarDatePicker(
            key: ValueKey(_end),
            initialDate: _end ? _to : _from,
            firstDate: DateTime(2020),
            lastDate: DateTime(2035),
            onDateChanged: (d) => setState(() {
              if (_end) {
                _to = d;
                if (_to.isBefore(_from)) _from = d;
              } else {
                _from = d;
                if (_to.isBefore(_from)) _to = d;
                _end = true;
              }
            }),
          ),
          FilledButton(
            key: const Key('period-apply'),
            onPressed: () => Navigator.pop(context, DateTimeRange(start: _from, end: _to)),
            child: Text(s['apply']),
          ),
        ]),
      ),
    );
  }
}
