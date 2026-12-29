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
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final buckets = stats.buckets();
    final top = buckets.fold(0, (m, b) => b.$3 > m ? b.$3 : m);
    final size = stats.bucketSize;
    final weekdays = s['weekdays'].split(' ');
    String label(DateTime from, DateTime to) => switch (size) {
          Bucket.day => weekdays[from.weekday - 1],
          Bucket.week => '${from.day}–${to.day}',
          Bucket.month => '${from.month}.${from.year % 100}',
        };
    return BeautyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s[switch (size) { Bucket.day => 'byDays', Bucket.week => 'byWeeks', Bucket.month => 'byMonths' }],
            style: t.bodySmall?.copyWith(color: z.muted)),
        const SizedBox(height: ZSpace.sm),
        SizedBox(
          height: 130,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (from, to, sum) in buckets)
              Expanded(
                child: Semantics(
                  label: '${label(from, to)}: ${money(sum)}',
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      if (sum > 0) FittedBox(fit: BoxFit.scaleDown, child: Text(_short(sum), style: t.labelSmall)),
                      Container(
                        height: top == 0 ? 2 : 2 + 90 * sum / top,
                        decoration: BoxDecoration(
                          color: sum == top && top > 0 ? z.primary : z.primary.withValues(alpha: .32),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                        ),
                      ),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(label(from, to), style: t.labelSmall?.copyWith(color: z.muted))),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }

  static String _short(int tenge) => tenge >= 1000 ? '${(tenge / 1000).round()}k' : '$tenge';
}
