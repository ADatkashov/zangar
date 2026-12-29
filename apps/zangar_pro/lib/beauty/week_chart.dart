import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/week_bars.dart';
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';

/// Paid amounts of the current week, Monday to Sunday, from the specialist's own visits.
class WeekChart extends StatelessWidget {
  const WeekChart(this.visits, {super.key});
  final List<Appointment> visits;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final monday = weekStart(CityTime.now());
    final sums = [
      for (var i = 0; i < 7; i++) paidSum(visitsOn(visits, DateTime(monday.year, monday.month, monday.day + i))),
    ];
    return BeautyCard(
      child: WeekBars(
        sums: sums,
        total: price(s, false, sums.fold(0, (a, b) => a + b)),
        lang: s.lang,
        label: s['dynamics'],
      ),
    );
  }
}
