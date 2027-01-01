import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'employee_screen.dart';
import 'price_format.dart' show formatPrice;
import 'specialist_presentation.dart';
import 'strings.dart';
import 'team_v31.dart';

/// Team statistics (BZ-V3-078): period, metric cards, completed orders by day, popular services and the specialists' load.
/// Figures come from `GET /partner/team-stats`; popular services are counted from the company's order list and are
/// left out when that list is at the server's cap, because it would be incomplete.
class TeamStatsScreen extends StatefulWidget {
  const TeamStatsScreen({super.key, required this.api, this.now});
  final OrdersApi api;

  /// Injected in tests; the app uses the device clock.
  final DateTime? now;

  @override
  State<TeamStatsScreen> createState() => _TeamStatsScreenState();
}

enum _Period { today, week, month, custom }

class _TeamStatsScreenState extends State<TeamStatsScreen> with LiveReload<TeamStatsScreen> {
  _Period _period = _Period.week;
  DateTimeRange? _custom;
  TeamStats? _stats;
  Map<String, Specialist> _people = const {};
  bool _failed = false;
  bool _loading = false;
  List<(String, int)> _popular = const [];

  /// The partner order list returns at most this many rows.
  static const _orderCap = 200;

  /// Completed orders of the period by service; empty when the list cannot be complete or did not load.
  Future<List<(String, int)>> _popularServices(DateTimeRange range) async {
    try {
      final orders = await widget.api.list();
      if (orders.length >= _orderCap) return const [];
      final end = DateUtils.addDaysToDate(range.end, 1);
      final counts = <String, int>{};
      for (final o in orders) {
        final at = o.slot;
        if (o.status != OrderStatus.completed || at.isBefore(range.start) || !at.isBefore(end)) continue;
        counts.update(o.serviceTitle, (n) => n + 1, ifAbsent: () => 1);
      }
      final rows = [for (final e in counts.entries) (e.key, e.value)]..sort((a, b) => b.$2.compareTo(a.$2));
      return rows.take(5).toList();
    } catch (_) {
      return const [];
    }
  }

  DateTime get _today {
    final n = widget.now ?? CityTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  DateTimeRange get _range => switch (_period) {
    _Period.today => DateTimeRange(start: _today, end: _today),
    _Period.week => DateTimeRange(start: _today.subtract(const Duration(days: 6)), end: _today),
    _Period.month => DateTimeRange(start: _today.subtract(const Duration(days: 29)), end: _today),
    _Period.custom => _custom ?? DateTimeRange(start: _today, end: _today),
  };

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.review, RealtimeTopics.availability, RealtimeTopics.membership};

  @override
  Future<void> liveReload() => _load();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final r = _range;
      final results = await Future.wait<Object>([widget.api.teamStats(r.start, r.end), widget.api.specialists()]);
      final popular = await _popularServices(r);
      if (!mounted) return;
      setState(() {
        _popular = popular;
        _stats = results[0] as TeamStats;
        _people = {for (final p in results[1] as List<Specialist>) p.id: p};
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  Future<void> _pick(_Period p) async {
    if (p == _Period.custom) {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: _today.subtract(const Duration(days: 365)),
        lastDate: _today,
        initialDateRange: _range,
      );
      if (picked == null) return;
      _custom = picked;
    }
    setState(() => _period = p);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return TeamPage(
      title: s['teamStatsTitle'],
      trailing: IconButton(
        key: const Key('refresh-team-stats'),
        tooltip: s['refresh'],
        onPressed: _loading ? null : _load,
        icon: const Icon(Icons.refresh),
      ),
      builder: _body,
    );
  }

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    if (_failed && _stats == null) {
      return BizErrorState(key: const Key('team-stats-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final stats = _stats;
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Semantics(header: true, child: Text(text, style: ZV31Text.section.copyWith(color: z.ink))),
    );
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        children: [
          TeamSegments(
            labels: [s['tsToday'], s['tsWeek'], s['tsMonth'], s['tsPeriod']],
            keys: [for (final p in _Period.values) Key('ts-period-${p.name}')],
            selected: _period.index,
            onSelected: (i) => _pick(_Period.values[i]),
          ),
          const SizedBox(height: 12),
          if (stats == null)
            for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: 12), child: ZSkeleton(height: 96))
          else ...[
            _figures(s, stats),
            heading(s['tsChart']),
            _chart(s, z, stats),
            if (_popular.isNotEmpty) ...[
              heading(s['v2Popular']),
              for (final (title, count) in _popular) ZV31ListRow(title: title, subtitle: '${s['v2OrdersCount']}: $count'),
            ],
            heading(s['statsLoadTitle']),
            _summary(s, z, stats),
            ..._personRows(s, z, stats),
          ],
        ],
      ),
    );
  }

  Widget _figures(Strings s, TeamStats st) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TeamMetricRow([
        TeamMetric(key: const Key('ts-completed'), label: s['statsCompleted'], value: '${st.completedOrders}'),
        TeamMetric(
          key: const Key('ts-revenue'),
          label: s['tsRevenue'],
          value: st.revenueTenge == null ? '—' : formatPrice(st.revenueTenge!),
          note: s['statsCompletedNote'],
        ),
      ]),
      const SizedBox(height: 12),
      TeamMetricRow([
        TeamMetric(key: const Key('ts-rating'), label: s['tsRating'], value: st.ratingAvg == null ? '—' : ratingText(s.lang, st.ratingAvg!)),
        TeamMetric(key: const Key('ts-active'), label: s['tsActive'], value: '${st.activeEmployees}'),
      ]),
    ],
  );

  Widget _chart(Strings s, ZV31 z, TeamStats st) {
    final start = _range.start;
    final values = st.dailyCompleted;
    return Semantics(
      key: const Key('ts-chart'),
      container: true,
      label: [for (final (i, n) in values.indexed) '${s['wd${DateUtils.addDaysToDate(start, i).weekday}']} $n'].join(', '),
      child: ExcludeSemantics(
        child: SizedBox(
          height: 150,
          width: double.infinity,
          child: CustomPaint(
            painter: _BarsPainter(
              values: values,
              start: start,
              bar: z.primary,
              text: z.inkMuted,
              weekday: (n) => s['wd$n'],
            ),
          ),
        ),
      ),
    );
  }

  /// Who is on an order, free or inactive right now.
  Widget _summary(Strings s, ZV31 z, TeamStats st) => DefaultTextStyle.merge(
    key: const Key('ts-load'),
    style: ZV31Text.caption.copyWith(color: z.inkMuted),
    child: TeamFacts([
      Text('${s['tsBusy']}: ${st.busy}'),
      Text('${s['tsFree']}: ${st.free}'),
      Text('${s['tsInactive']}: ${st.inactive}'),
    ]),
  );

  List<Widget> _personRows(Strings s, ZV31 z, TeamStats st) {
    final rows = [...st.employees]..sort((a, b) => b.completed.compareTo(a.completed));
    return [
      for (final e in rows)
        InkWell(
          key: Key('team-stat-${e.id}'),
          onTap: _people[e.id] == null ? null : () => _openPerson(_people[e.id]!),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                TeamAvatar(name: _people[e.id]?.name ?? '?'),
                const SizedBox(width: 12),
                Expanded(
                  child: DefaultTextStyle.merge(
                    style: ZV31Text.caption.copyWith(color: z.inkMuted),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_people[e.id]?.name ?? '—', style: ZV31Text.subtitle.copyWith(color: z.ink)),
                        TeamFacts([
                          Text(s['statsCompletedFact'].replaceAll('{n}', '${e.completed}')),
                          if (e.rating != null) Wrap(spacing: 4, children: [Text(s['statsRatingWord']), Text(ratingText(s.lang, e.rating!))]),
                        ]),
                      ],
                    ),
                  ),
                ),
                if (_people[e.id] != null) ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: z.inkMuted),
              ],
            ),
          ),
        ),
    ];
  }

  Future<void> _openPerson(Specialist person) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EmployeeScreen(api: widget.api, specialist: person)));
    if (mounted) await _load();
  }
}

/// Completed orders by day: the figure above each bar, the weekday (or the date on long periods) below.
class _BarsPainter extends CustomPainter {
  _BarsPainter({required this.values, required this.start, required this.bar, required this.text, required this.weekday});
  final List<int> values;
  final DateTime start;
  final Color bar;
  final Color text;
  final String Function(int weekday) weekday;

  TextPainter _label(String value) => TextPainter(
    text: TextSpan(text: value, style: ZV31Text.micro.copyWith(color: text)),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final n = values.length;
    if (n == 0) return;
    const above = 20.0;
    const below = 22.0;
    final plot = size.height - above - below;
    final max = math.max(1, values.fold<int>(0, math.max));
    final dense = n > 10;
    final slot = size.width / n;
    final width = math.min(32.0, slot * .65);
    for (var i = 0; i < n; i++) {
      final height = math.max(values[i] == 0 ? 2.0 : 8.0, plot * values[i] / max);
      final center = slot * i + slot / 2;
      final top = above + plot - height;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(center - width / 2, top, width, height), Radius.circular(math.min(8, width / 2))),
        Paint()..color = bar,
      );
      final day = DateUtils.addDaysToDate(start, i);
      if (!dense) {
        final value = _label('${values[i]}');
        value.paint(canvas, Offset(center - value.width / 2, top - 18));
      }
      if (!dense || i % math.max(1, n ~/ 7) == 0) {
        final name = _label(dense ? '${day.day}' : weekday(day.weekday));
        name.paint(canvas, Offset(center - name.width / 2, above + plot + 6));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => old.values != values || old.start != start;
}
