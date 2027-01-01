import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../services/services_api.dart';
import 'strings.dart';

/// Bar chart of the daily view counts (BZ-V3-102) over the real `daily` series: the value
/// above each bar and the day below. Long periods keep only a few of those labels.
class ServiceViewsChart extends StatelessWidget {
  const ServiceViewsChart({super.key, required this.daily, this.height = 150});
  final List<ServiceDailyPoint> daily;
  final double height;

  static String shortDate(String iso, String lang) {
    final p = iso.split('-');
    if (p.length != 3) return iso;
    final months = lang == 'kk' ? monthsKk : lang == 'en' ? monthsEn : monthsRu;
    return '${int.parse(p[2])} ${months[int.parse(p[1]) - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final lang = Strings.of(context).lang;
    final style = ZV31Text.caption.copyWith(color: z.inkMuted);
    final n = daily.length;
    final dense = n > 10;
    final peak = daily.fold(1, (m, d) => d.views > m ? d.views : m);
    // A long series labels only its first, middle and latest day.
    final labelled = {if (n > 0) ...[0, n ~/ 2, n - 1]};
    return Semantics(
      label: [for (final d in daily) '${shortDate(d.date, lang)}: ${d.views}'].join(', '),
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, d) in daily.indexed) ...[
                  if (i > 0) SizedBox(width: dense ? (n > 40 ? 1 : 2) : 14),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (!dense) FittedBox(fit: BoxFit.scaleDown, child: Text('${d.views}', style: style)),
                        const SizedBox(height: 4),
                        Container(
                          height: (height - 28) * d.views / peak,
                          decoration: BoxDecoration(color: z.primary, borderRadius: BorderRadius.circular(dense ? 2 : 8)),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (dense)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [for (final i in labelled) Text(shortDate(daily[i].date, lang), style: style)],
            )
          else
            Row(
              children: [
                for (final (i, d) in daily.indexed) ...[
                  if (i > 0) const SizedBox(width: 14),
                  Expanded(
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text('${int.tryParse(d.date.split('-').last) ?? d.date}', style: style)),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}
