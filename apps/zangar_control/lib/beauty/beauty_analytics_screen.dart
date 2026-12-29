import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/strings.dart';
import 'beauty_cities.dart';
import 'beauty_kit.dart';
import 'beauty_metrics.dart';

/// Design V2 analytics of the direction on `GET /control/analytics`: counts and money only, never who the clients are.
class BeautyAnalyticsScreen extends StatefulWidget {
  const BeautyAnalyticsScreen({super.key, required this.api, this.cities});
  final BeautyControlApi api;
  final BeautyCities? cities;

  @override
  State<BeautyAnalyticsScreen> createState() => _BeautyAnalyticsScreenState();
}

class _BeautyAnalyticsScreenState extends State<BeautyAnalyticsScreen> {
  int _days = 7;
  String? _city;
  Future<Map<String, String>>? _names;

  Future<BeautyPlatformAnalytics> _load() {
    final now = CityTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return widget.api.analytics(from: today.subtract(Duration(days: _days - 1)), to: today, city: _city);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    _names ??= cityNames(widget.cities, Localizations.localeOf(context).languageCode);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
          child: Wrap(
            spacing: ZSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (days, key) in const [(1, 'periodToday'), (7, 'periodWeek'), (30, 'periodMonth')])
                ChoiceChip(
                  key: Key('beauty-analytics-$days'),
                  label: Text(s[key]),
                  selected: _days == days,
                  onSelected: (_) => setState(() => _days = days),
                ),
              FutureBuilder<Map<String, String>>(
                future: _names,
                builder: (context, snapshot) {
                  final names = snapshot.data ?? const <String, String>{};
                  if (names.isEmpty) return const SizedBox.shrink();
                  return DropdownButton<String?>(
                    key: const Key('beauty-analytics-city'),
                    value: _city,
                    items: [
                      DropdownMenuItem(value: null, child: Text(s['beautyAllCities'])),
                      for (final MapEntry(:key, :value) in names.entries) DropdownMenuItem(value: key, child: Text(value)),
                    ],
                    onChanged: (city) => setState(() => _city = city),
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: BeautyLoad<BeautyPlatformAnalytics>(
            version: (_days, _city),
            load: _load,
            builder: (context, data, _) => _figures(context, data),
          ),
        ),
      ],
    );
  }

  Widget _figures(BuildContext context, BeautyPlatformAnalytics data) {
    final s = Strings.of(context);
    int sum(int Function(BeautyDayFigures) of) => data.days.fold(0, (n, d) => n + of(d));
    final heading = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800);
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        BeautyMetrics(children: [
          BeautyMetric('visits', s['beautyVisits'], groupAmount(sum((d) => d.appointments)), Icons.assignment_outlined,
              '${s['beautyStatus_completed']}: ${sum((d) => d.completed)}'),
          BeautyMetric('received', s['beautyRevenue'], formatTenge(sum((d) => d.received)), Icons.payments_outlined,
              s['beautyReceivedNote']),
          BeautyMetric('clients', s['beautyUniqueClients'], groupAmount(data.uniqueClients), Icons.people_outline,
              '${s['beautyReturningClients']}: ${data.returningClients}'),
          BeautyMetric('lost', s['beautyCancelledVisits'], groupAmount(sum((d) => d.cancelled)), Icons.event_busy_outlined,
              '${s['beautyStatus_declined']}: ${sum((d) => d.declined)} · ${s['beautyStatus_no_show']}: ${sum((d) => d.noShow)}'),
        ]),
        const SizedBox(height: ZSpace.md),
        Text(s['beautyByDay'], style: heading),
        const SizedBox(height: ZSpace.sm),
        BeautyDayBars(days: data.days),
        const SizedBox(height: ZSpace.md),
        Text(s['beautyTopSalons'], style: heading),
        const SizedBox(height: ZSpace.sm),
        if (data.topSalons.isEmpty)
          ZCard(child: Text(s['beautyNoFigures'], style: mutedStyle(context)))
        else
          for (final salon in data.topSalons)
            Padding(
              padding: const EdgeInsets.only(bottom: ZSpace.sm),
              child: ZCard(
                padding: EdgeInsets.zero,
                child: BeautyItem(
                  key: Key('beauty-top-${salon.id}'),
                  icon: Icons.storefront_outlined,
                  title: salon.name,
                  subtitle: '${s['beautyVisits']}: ${salon.appointments} · ${s['beautyStatus_completed']}: ${salon.completed}',
                  trailing: Text(formatTenge(salon.received), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ),
      ],
    );
  }
}
