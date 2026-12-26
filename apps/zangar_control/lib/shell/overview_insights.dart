import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'insights_api.dart';
import '../ui/control_palette.dart';

/// Dashboard insight cards (slot 006): paid turnover, average published rating and the busiest cities.
/// Everything comes from the server aggregate; a missing value is shown as an honest absence, never invented.
class OverviewInsights extends StatelessWidget {
  const OverviewInsights({super.key, required this.future});

  final Future<DashboardInsights?> future;

  /// 42580000 -> "42 580 000 ₸" with non-breaking spaces.
  static String money(int tenge) {
    final digits = tenge.abs().toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write('\u00a0');
      out.write(digits[i]);
    }
    return '${tenge < 0 ? '-' : ''}$out\u00a0₸';
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return FutureBuilder<DashboardInsights?>(
      future: future,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState != ConnectionState.done;
        final data = snapshot.data;
        final t = Theme.of(context).textTheme;
        Widget body(Widget Function(DashboardInsights d) ready) {
          if (loading) {
            return const ZSkeleton(width: 96, height: 28);
          }
          if (data == null) {
            return Text(s['overviewUnavailable'], style: t.bodyMedium);
          }
          return ready(data);
        }

        final turnover = _Card(
          key: const Key('insight-turnover'),
          icon: Icons.payments_outlined,
          title: s['dashTurnover'],
          child: body(
            (d) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(money(d.turnoverTenge), style: t.headlineMedium),
                ),
                const SizedBox(height: ZSpace.xs),
                Text(
                  '${s['dashPaidOrders']}${d.paidOrders}',
                  style: t.bodySmall,
                ),
              ],
            ),
          ),
        );
        final rating = _Card(
          key: const Key('insight-rating'),
          icon: Icons.star_outline,
          title: s['dashAvgRating'],
          child: body(
            (d) => d.rating == null
                ? Text(s['dashNoReviews'], style: t.bodyMedium)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.rating!.toStringAsFixed(1),
                        style: t.headlineMedium,
                      ),
                      const SizedBox(height: ZSpace.xs),
                      Text('${d.reviews}', style: t.bodySmall),
                    ],
                  ),
          ),
        );
        final cities = _Card(
          key: const Key('insight-cities'),
          icon: Icons.location_city_outlined,
          title: s['dashTopCities'],
          child: body((d) {
            if (d.cities.isEmpty) {
              return Text(s['dashNoCities'], style: t.bodyMedium);
            }
            final top = d.cities.first.orders;
            return Column(
              children: [
                for (final (i, c) in d.cities.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 22,
                          child: Text('${i + 1}', style: t.bodySmall),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(c.city, overflow: TextOverflow.ellipsis),
                        ),
                        Expanded(
                          flex: 4,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: top == 0 ? 0 : c.orders / top,
                              child: Container(
                                height: 8,
                                decoration: BoxDecoration(
                                  color: controlViolet,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 48,
                          child: Text('${c.orders}', textAlign: TextAlign.end),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          }),
        );
        return LayoutBuilder(
          builder: (context, bounds) {
            final wide = bounds.maxWidth >= 760;
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [turnover, rating, cities]
                    .expand((w) => [w, const SizedBox(height: ZSpace.md)])
                    .toList(),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.md),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: turnover),
                    const SizedBox(width: ZSpace.md),
                    Expanded(child: rating),
                    const SizedBox(width: ZSpace.md),
                    Expanded(flex: 2, child: cities),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => ZCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(icon, size: 19, color: controlViolet),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleSmall),
            ),
          ],
        ),
        const SizedBox(height: ZSpace.sm),
        child,
      ],
    ),
  );
}
