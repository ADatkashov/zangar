import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import 'money_model.dart';

/// Confirmed payments by day, week or month of the period; the largest bar is filled.
class PaymentBars extends StatelessWidget {
  const PaymentBars(this.stats, {super.key});
  final MoneyStats stats;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final buckets = stats.buckets();
    final top = buckets.fold(0, (m, b) => b.$3 > m ? b.$3 : m);
    final size = stats.bucketSize;
    final weekdays = s['weekdays'].split(' ');
    String label(DateTime from, DateTime to) => switch (size) {
          Bucket.day => weekdays[from.weekday - 1],
          Bucket.week => '${from.day}–${to.day}',
          Bucket.month => '${from.month}.${from.year % 100}',
        };
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SalonSection(s[switch (size) { Bucket.day => 'byDays', Bucket.week => 'byWeeks', Bucket.month => 'byMonths' }]),
      const SizedBox(height: 8),
      SizedBox(
        height: 150,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (from, to, sum) in buckets)
            Expanded(
              child: Semantics(
                label: '${label(from, to)}: ${money(sum)}',
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    FittedBox(fit: BoxFit.scaleDown, child: Text(_thousands(sum), style: muted)),
                    Container(
                      height: 4 + 96 * (top == 0 ? 0 : sum / top),
                      decoration: BoxDecoration(
                          color: sum == 0 ? z.divider : z.primary, borderRadius: BorderRadius.circular(z.radiusTag)),
                    ),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(label(from, to), style: muted)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }

  static String _thousands(int tenge) {
    if (tenge % 1000 == 0) return '${tenge ~/ 1000}';
    return (tenge / 1000).toStringAsFixed(1).replaceAll('.', ',');
  }
}
