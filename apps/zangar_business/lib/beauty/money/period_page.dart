import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'money_model.dart';

/// A page that chooses the period on top and shows the totals of it (BZ-V3-172 and 173).
class PeriodPage extends StatefulWidget {
  const PeriodPage({super.key, required this.api, required this.title, required this.builder});
  final BeautyApi api;
  final String title;

  /// [report] is the server's totals of the period, null on a server without reports.
  final List<Widget> Function(BuildContext context, MoneyStats stats, FinanceReport? report, Future<void> Function() reload) builder;

  static const periods = [Period.week, Period.month, Period.quarter];

  @override
  State<PeriodPage> createState() => _PeriodPageState();
}

class _PeriodPageState extends State<PeriodPage> {
  Period _period = Period.month;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final range = periodRange(_period, CityTime.now());
    return BeautyPage(
      title: widget.title,
      body: BeautyLoad<(AppointmentList, FinanceReport?)>(
        key: ValueKey('${range.start}-${range.end}'),
        load: () async => (
          await widget.api.appointmentList(from: range.start, to: range.end),
          await widget.api.financeReport(range.start, range.end),
        ),
        builder: (context, data, reload) => BeautyList(children: [
          SalonSegments(
            labels: [for (final p in PeriodPage.periods) s[p.name]],
            selected: PeriodPage.periods.indexOf(_period),
            onSelected: (i) => setState(() => _period = PeriodPage.periods[i]),
          ),
          if (data.$1.truncated) BizNote(s['truncated'], warning: true),
          ...widget.builder(context, MoneyStats(data.$1.items, range), data.$2, reload),
        ]),
      ),
    );
  }
}
