import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart' show weekdayShort;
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
    final z = ZangarColors.of(context);
    final monday = weekStart(CityTime.now());
    final sums = [
      for (var i = 0; i < 7; i++) paidSum(visitsOn(visits, DateTime(monday.year, monday.month, monday.day + i))),
    ];
    final top = math.max(1, sums.reduce(math.max));
    final total = sums.fold(0, (a, b) => a + b);
    return BeautyCard(
      child: Semantics(
        label: '${s['dynamics']}: ${price(s, false, total)}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              price(s, false, total),
              key: const Key('week-total'),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: z.ink),
            ),
            const SizedBox(height: 10),
            ExcludeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          children: [
                            Container(
                              height: 3 + 70 * sums[i] / top,
                              decoration: BoxDecoration(
                                color: sums[i] == top ? z.primary : z.primary.withValues(alpha: .28),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              weekdayShort(s.lang, i + 1),
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(fontSize: 10, color: z.muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
