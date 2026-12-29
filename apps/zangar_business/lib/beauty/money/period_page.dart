import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'money_model.dart';
import 'period_sheet.dart';

/// A page whose header chooses the period and whose body shows the totals of it.
class PeriodPage extends StatefulWidget {
  const PeriodPage({super.key, required this.api, required this.title, required this.periods, required this.builder,
      this.initial = Period.month, this.actions});
  final BeautyApi api;
  final String title;
  final List<Period> periods;
  final Period initial;
  final List<Widget>? actions;
  /// [report] is the server's totals of the period, null on a server without reports.
  final List<Widget> Function(BuildContext context, MoneyStats stats, FinanceReport? report, Future<void> Function() reload) builder;

  @override
  State<PeriodPage> createState() => _PeriodPageState();
}

class _PeriodPageState extends State<PeriodPage> {
  late Period _period = widget.initial;
  DateTimeRange? _custom;

  Future<void> _select(int index) async {
    final next = widget.periods[index];
    if (next == Period.custom) {
      final picked = await showPeriodSheet(context, periodRange(_period, CityTime.now(), _custom));
      if (picked == null || !mounted) return;
      _custom = picked;
    }
    setState(() => _period = next);
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final range = periodRange(_period, CityTime.now(), _custom);
    return BeautyPage(
      title: widget.title,
      actions: widget.actions,
      pills: BeautySegments(
        labels: [for (final p in widget.periods) s[p == Period.custom ? 'period' : p.name]],
        selected: widget.periods.indexOf(_period),
        onSelected: _select,
      ),
      body: BeautyLoad<(AppointmentList, FinanceReport?)>(
        key: ValueKey('${range.start}-${range.end}'),
        load: () async => (
          await widget.api.appointmentList(from: range.start, to: range.end),
          await widget.api.financeReport(range.start, range.end),
        ),
        builder: (context, data, reload) => BeautyList(children: [
          if (data.$1.truncated) BeautyNote(s['truncated'], warning: true),
          Text('${day(context, range.start)} – ${day(context, range.end)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted)),
          ...widget.builder(context, MoneyStats(data.$1.items, range), data.$2, reload),
        ]),
      ),
    );
  }
}

