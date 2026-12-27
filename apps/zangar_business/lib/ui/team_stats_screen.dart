import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'price_format.dart' show formatPrice;
import 'biz_colors.dart';
import 'specialist_presentation.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Team statistics (reference 52): period pills, four KPI tiles, a completed-orders bar chart,
/// the employee performance list and the team load donut. Every figure comes from
/// `GET /partner/team-stats` (W3); nothing is derived on the device except the labels.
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
      if (!mounted) return;
      setState(() {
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
    return Scaffold(
      appBar: BizAppBar(
        title: Text(s['teamStatsTitle']),
        actions: [
          IconButton(key: const Key('refresh-team-stats'), tooltip: s['refresh'], onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: _body(s),
    );
  }

  Widget _body(Strings s) {
    if (_failed && _stats == null) {
      return ZErrorState(key: const Key('team-stats-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load);
    }
    final stats = _stats;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          _periods(s),
          const SizedBox(height: ZSpace.md),
          if (stats == null)
            for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 96))
          else ...[
            _kpis(s, stats),
            const SizedBox(height: ZSpace.md),
            _chart(s, stats),
            const SizedBox(height: ZSpace.md),
            _efficiency(s, stats),
            const SizedBox(height: ZSpace.md),
            _load2(s, stats),
          ],
        ],
      ),
    );
  }

  Widget _periods(Strings s) {
    final z = ZangarColors.of(context);
    Widget pill(_Period p, String label) {
      final on = _period == p;
      return Expanded(
        child: Material(
          color: on ? z.primary : BizColors.brandTrack,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: Key('ts-period-${p.name}'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => _pick(p),
            child: Container(
              height: 40,
              alignment: Alignment.center,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: on ? Colors.white : z.ink))),
              ),
            ),
          ),
        ),
      );
    }

    return Row(children: [
      pill(_Period.today, s['tsToday']),
      const SizedBox(width: ZSpace.sm),
      pill(_Period.week, s['tsWeek']),
      const SizedBox(width: ZSpace.sm),
      pill(_Period.month, s['tsMonth']),
      const SizedBox(width: ZSpace.sm),
      pill(_Period.custom, s['tsPeriod']),
    ]);
  }

  Widget _card({required Widget child, Key? key}) => DecoratedBox(
    key: key,
    decoration: BoxDecoration(
      color: ZangarColors.of(context).card,
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [BoxShadow(color: BizColors.shadow, blurRadius: 16, offset: Offset(0, 4))],
    ),
    child: Padding(padding: const EdgeInsets.all(ZSpace.md), child: child),
  );

  Widget _kpis(Strings s, TeamStats st) {
    final z = ZangarColors.of(context);
    final rating = st.ratingAvg == null ? '—' : ratingText(s.lang, st.ratingAvg!);
    Widget kpi(IconData icon, String value, String label, Key key) => Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: ZSpace.sm, horizontal: 2),
        decoration: BoxDecoration(color: z.card, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: BizColors.shadow, blurRadius: 10, offset: Offset(0, 3))]),
        child: Column(
          key: key,
          children: [
          Icon(icon, color: z.primary, size: 26),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
          Text(label, maxLines: 3, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.ink)),
          ],
        ),
      ),
    );
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        kpi(Icons.groups_outlined, '${st.activeEmployees}', s['tsActive'], const Key('ts-active')),
        kpi(Icons.assignment_turned_in_outlined, '${st.completedOrders}', s['tsCompleted'], const Key('ts-completed')),
        kpi(Icons.account_balance_wallet_outlined, formatPrice(st.revenueTenge), s['tsRevenue'], const Key('ts-revenue')),
        kpi(Icons.star_outline_rounded, rating, s['tsRating'], const Key('ts-rating')),
    ]);
  }

  Widget _chart(Strings s, TeamStats st) {
    final z = ZangarColors.of(context);
    final r = _range;
    return _card(
      key: const Key('ts-chart'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s['tsChart'], style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.sm),
        SizedBox(
          height: 200,
          width: double.infinity,
          child: CustomPaint(
            painter: _BarsPainter(values: st.dailyCompleted, start: r.start, bar: z.primary, soft: BizColors.violetMuted, grid: z.outline, text: z.muted, ink: z.ink, font: Theme.of(context).textTheme.bodySmall!, weekday: (n) => s['wd$n'], bubble: (day, n) => '${s['wd${day.weekday}']}, $n ${s['tsOrders']}'),
          ),
        ),
      ]),
    );
  }

  Widget _efficiency(Strings s, TeamStats st) {
    final z = ZangarColors.of(context);
    final rows = [...st.employees]..sort((a, b) => b.completed.compareTo(a.completed));
    return _card(
      key: const Key('ts-efficiency'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s['tsEfficiency'], style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.sm),
        for (final e in rows)
          Padding(
            key: Key('team-stat-${e.id}'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              CircleAvatar(radius: 22, backgroundColor: BizColors.brandAvatar, child: Text(specialistInitials(_people[e.id]?.name ?? '?'), style: TextStyle(color: z.primary, fontWeight: FontWeight.w800))),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_people[e.id]?.name ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  Text(_people[e.id]?.specialtyFor(s.lang) ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${e.completed}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                Text(s['tsOrders'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
              ]),
              const SizedBox(width: ZSpace.sm),
              DecoratedBox(
                decoration: BoxDecoration(color: BizColors.brandTrack, borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.star_rounded, size: 16, color: BizColors.star),
                    const SizedBox(width: 2),
                    Text(e.rating == null ? '—' : ratingText(s.lang, e.rating!), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _load2(Strings s, TeamStats st) {
    final z = ZangarColors.of(context);
    final total = st.busy + st.free + st.inactive;
    final pct = total == 0 ? 0 : ((st.busy + st.free) * 100 / total).round();
    Widget legend(Color c, String label, int n) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Expanded(child: Text('$label — $n', maxLines: 2, overflow: TextOverflow.ellipsis)),
      ]),
    );
    const busyColor = BizColors.brand;
    const freeColor = BizColors.violetMuted;
    const offColor = Color(0xFFDAD3EA);
    return _card(
      key: const Key('ts-load'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s['tsLoad'], style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: ZSpace.sm),
        Row(children: [
          SizedBox(
            width: 110,
            height: 110,
            child: CustomPaint(
              painter: _DonutPainter(parts: [st.busy.toDouble(), st.free.toDouble(), st.inactive.toDouble()], colors: const [busyColor, freeColor, offColor]),
              child: Center(child: Text('$pct%', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: z.ink))),
            ),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Column(children: [
              legend(busyColor, s['tsBusy'], st.busy),
              legend(freeColor, s['tsFree'], st.free),
              legend(offColor, s['tsInactive'], st.inactive),
            ]),
          ),
        ]),
      ]),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.values,
    required this.start,
    required this.bar,
    required this.soft,
    required this.grid,
    required this.text,
    required this.ink,
    required this.font,
    required this.weekday,
    required this.bubble,
  });
  final List<int> values;
  final DateTime start;
  final Color bar;
  final Color soft;
  final Color grid;
  final Color text;
  final Color ink;
  final TextStyle font;
  final String Function(int weekday) weekday;
  final String Function(DateTime day, int count) bubble;

  TextPainter _tp(String t, {Color? color, double size = 11, FontWeight? weight}) =>
      TextPainter(text: TextSpan(text: t, style: font.copyWith(fontSize: size, color: color ?? text, fontWeight: weight)), textDirection: TextDirection.ltr, textAlign: TextAlign.center)..layout();

  @override
  void paint(Canvas canvas, Size size) {
    const left = 26.0;
    final dense = values.length > 10;
    final bottom = dense ? 18.0 : 36.0;
    const topPad = 34.0;
    final plotH = size.height - bottom - topPad;
    final maxV = math.max(1, values.fold<int>(0, math.max));
    final top = ((maxV + 4) ~/ 5) * 5;
    final gridPaint = Paint()
      ..color = grid.withValues(alpha: 0.5)
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = topPad + plotH - plotH * i / 4;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), gridPaint);
      final tp = _tp('${top * i ~/ 4}');
      tp.paint(canvas, Offset(left - 6 - tp.width, y - tp.height / 2));
    }
    final n = values.length;
    if (n == 0) return;
    final slot = (size.width - left) / n;
    final barW = math.min(30.0, slot * 0.62);
    final highest = values.indexOf(values.reduce(math.max));
    for (var i = 0; i < n; i++) {
      final h = plotH * values[i] / top;
      final x = left + slot * i + (slot - barW) / 2;
      final rect = RRect.fromRectAndCorners(Rect.fromLTWH(x, topPad + plotH - h, barW, h), topLeft: const Radius.circular(7), topRight: const Radius.circular(7));
      final hi = i == highest && values[i] > 0;
      canvas.drawRRect(
        rect,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: hi ? [bar, BizColors.violetDeep] : [BizColors.violetMuted, const Color(0xFFD8C8FA)])
              .createShader(rect.outerRect),
      );
      final day = start.add(Duration(days: i));
      final cx = x + barW / 2;
      if (!dense) {
        final w = _tp(weekday(day.weekday), color: ink);
        w.paint(canvas, Offset(cx - w.width / 2, topPad + plotH + 6));
        final v = _tp('${values[i]}', color: ink, weight: FontWeight.w700);
        v.paint(canvas, Offset(cx - v.width / 2, topPad + plotH + 20));
      } else if (i % math.max(1, n ~/ 7) == 0) {
        final d = _tp('${day.day}');
        d.paint(canvas, Offset(cx - d.width / 2, topPad + plotH + 4));
      }
      if (hi) {
        final tp = _tp(bubble(day, values[i]), color: Colors.white, size: 11, weight: FontWeight.w600);
        final bw = tp.width + 20;
        final bx = (cx - bw / 2).clamp(left, size.width - bw);
        final by = topPad + plotH - h - 34;
        final bubbleRect = RRect.fromRectAndRadius(Rect.fromLTWH(bx, by, bw, 24), const Radius.circular(10));
        canvas.drawRRect(bubbleRect, Paint()..color = bar);
        final tail = Path()
          ..moveTo(cx - 6, by + 24)
          ..lineTo(cx + 6, by + 24)
          ..lineTo(cx, by + 31)
          ..close();
        canvas.drawPath(tail, Paint()..color = bar);
        tp.paint(canvas, Offset(bx + 10, by + 12 - tp.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => old.values != values || old.start != start;
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.parts, required this.colors});
  final List<double> parts;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final total = parts.fold<double>(0, (a, b) => a + b);
    final rect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.butt;
    if (total == 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, stroke..color = colors.last);
      return;
    }
    var a = -math.pi / 2;
    for (var i = 0; i < parts.length; i++) {
      final sweep = math.pi * 2 * parts[i] / total;
      if (sweep > 0) canvas.drawArc(rect, a, sweep, false, stroke..color = colors[i]);
      a += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.parts != parts;
}
