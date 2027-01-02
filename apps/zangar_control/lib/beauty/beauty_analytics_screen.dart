import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/amount_format.dart';
import '../ui/people_v31.dart';
import '../ui/strings.dart';
import 'beauty_cities.dart';
import 'beauty_kit.dart';
import 'beauty_metrics.dart';

/// Analytics of the direction on `GET /control/analytics` (V3.1 127:248355): counts and money only, never who the
/// clients are.
class BeautyAnalyticsScreen extends StatefulWidget {
  const BeautyAnalyticsScreen({super.key, required this.api, this.cities});
  final BeautyControlApi api;
  final BeautyCities? cities;

  @override
  State<BeautyAnalyticsScreen> createState() => _BeautyAnalyticsScreenState();
}

class _BeautyAnalyticsScreenState extends State<BeautyAnalyticsScreen> {
  int _days = 30;
  String _city = '';
  Map<String, String> _cities = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    cityNames(widget.cities, Strings.of(context).lang).then((names) {
      if (mounted) setState(() => _cities = names);
    });
  }

  Future<BeautyPlatformAnalytics> _load() {
    final now = CityTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return widget.api.analytics(from: today.subtract(Duration(days: _days - 1)), to: today, city: _city.isEmpty ? null : _city);
  }

  @override
  Widget build(BuildContext context) => PeopleTheme(builder: _content);

  Widget _content(BuildContext context) {
    final s = Strings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Wrap(
            spacing: 8,
            children: [
              PFilterChip(
                key: const Key('beauty-analytics-period'),
                label: s['beautyPeriod$_days'],
                value: '$_days',
                neutral: '30',
                options: {for (final days in const [1, 7, 30]) '$days': s['beautyPeriod$days']},
                onSelected: (v) => setState(() => _days = int.parse(v)),
              ),
              if (_cities.isNotEmpty)
                PFilterChip(
                  key: const Key('beauty-analytics-city'),
                  label: s['beautyAllCities'],
                  value: _city,
                  neutral: '',
                  options: {'': s['beautyAllCities'], ..._cities},
                  onSelected: (v) => setState(() => _city = v),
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
    final z = ZV31.of(context);
    int sum(int Function(BeautyDayFigures) of) => data.days.fold(0, (n, d) => n + of(d));
    PKpi count(String id, String label, int value, {String? hint, Color? color}) =>
        PKpi(key: Key('beauty-kpi-$id'), label: label, value: groupAmount(value), hint: hint, color: color);
    final bars = BeautyBars(
      title: s['beautyByDay'],
      bars: [for (final d in data.days) (label: '${d.date.day}', value: d.appointments)],
    );
    final top = _topSalons(context, data.topSalons);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        PKpiRow(
          tiles: [
            count('visits', s['beautyVisits'], sum((d) => d.appointments)),
            count('done', s['beautyStatus_completed'], sum((d) => d.completed)),
            PKpi(
              key: const Key('beauty-kpi-received'),
              label: s['beautyRevenue'],
              value: formatTenge(sum((d) => d.received)),
              hint: s['beautyReceivedNote'],
            ),
            count('clients', s['beautyUniqueClients'], data.uniqueClients,
                hint: '${s['beautyReturningClients']}: ${data.returningClients}'),
          ],
        ),
        const SizedBox(height: 16),
        PKpiRow(
          tiles: [
            count('cancelled', s['beautyCancelledVisits'], sum((d) => d.cancelled)),
            count('declined', s['beautyStatus_declined'], sum((d) => d.declined)),
            count('no-show', s['beautyStatus_no_show'], sum((d) => d.noShow), color: z.warningFg),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, bounds) => bounds.maxWidth < 900
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [bars, const SizedBox(height: 16), top])
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Expanded(child: bars), const SizedBox(width: 16), SizedBox(width: 420, child: top)],
                ),
        ),
      ],
    );
  }

  Widget _topSalons(BuildContext context, List<BeautySalonFigures> salons) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return PCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s['beautyTopSalons'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
          if (salons.isEmpty) Text(s['beautyNoFigures'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
          for (final salon in salons) PLine(salon.name, groupAmount(salon.appointments), key: Key('beauty-top-${salon.id}')),
        ],
      ),
    );
  }
}
