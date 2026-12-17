import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import '../disputes/disputes_api.dart';
import '../disputes/models.dart' show ControlApiException;
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../support/support_api.dart';
import '../ui/access_denied_screen.dart';
import '../ui/orders_screen.dart' show orderStatusKind, orderStatusLabel;
import '../ui/strings.dart';
import 'overview_stats.dart';

/// Dashboard (slot 006): KPIs and attention queues from the existing control lists.
/// Prefer the server snapshot. Older servers can still render bounded list counts.
class OverviewScreen extends StatefulWidget {
  const OverviewScreen({
    super.key,
    required this.disputes,
    required this.support,
    this.orders,
    this.partners,
    this.catalog,
    required this.onDisputes,
    required this.onSupport,
    this.onOrders,
  });

  final DisputesApi disputes;
  final SupportApi support;
  final ControlOrdersApi? orders;
  final PartnersApi? partners;
  final CatalogApi? catalog;
  final VoidCallback onDisputes;
  final VoidCallback onSupport;
  final VoidCallback? onOrders;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  late Future<int?> _disputes;
  late Future<int?> _support;
  late Future<List<ControlOrder>?> _orders;
  late Future<String?> _clients;
  late Future<String?> _partners;
  late Future<DashboardSummary?> _summary;

  /// (length in days, days ago, chip key, label key) — ref 060 period pills.
  static const _periods = <(int, int, String, String)>[
    (1, 0, 'period-today', 'periodToday'),
    (1, 1, 'period-yesterday', 'periodYesterday'),
    (7, 0, 'period-week', 'periodWeek'),
    (30, 0, 'period-month', 'periodMonth'),
  ];
  int _periodIndex = 0;
  (int, int) get _period =>
      (_periods[_periodIndex].$1, _periods[_periodIndex].$2);

  late DateTime _asOf;

  String _rangeLabel(DateTime asOf) {
    final (days, ago) = _period;
    final (:start, :end) = dashboardDates(asOf, days, ago);
    String fmt(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
    return start == end ? fmt(start) : '${fmt(start)} – ${fmt(end)}';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<int?> _openDisputesCount() async {
    try {
      final all = await widget.disputes.list();
      return all.where((d) => d.isOpen).length;
    } catch (_) {
      return null;
    }
  }

  void _load() {
    _asOf = almatyWallNow(DateTime.now());
    _disputes = _openDisputesCount();
    _support = _count(() => widget.support.list(status: 'open'));
    _orders = _fetch(widget.orders?.list);
    _summary = _loadSummary();
    _clients = _summary.then<String?>((value) async {
      if (value != null) return value.clients.toString();
      return _clientTotal();
    }, onError: (Object _) => null);
    _partners = _summary.then<String?>((value) async {
      if (value != null) return value.partners.toString();
      final count = await _count(widget.partners?.partners);
      return count == null
          ? null
          : count >= 500
          ? '≥$count'
          : '$count';
    }, onError: (Object _) => null);
  }

  Future<DashboardSummary?> _loadSummary() async {
    final api = widget.orders;
    if (api is! DashboardApi) return null;
    try {
      return await (api as DashboardApi).dashboard();
    } on ControlApiException catch (e) {
      if (e.forbidden || e.status == 401) rethrow;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _clientTotal() async {
    final api = widget.catalog;
    if (api == null) return null;
    if (api is ClientPageApi) {
      try {
        final page = await (api as ClientPageApi).clientPage(
          query: '',
          activity: 'all',
          sort: 'last',
          limit: 1,
          offset: 0,
        );
        return page.total.toString();
      } on ControlApiException catch (e) {
        if (!e.notFound) return null;
      } catch (_) {
        return null;
      }
    }
    final total = await _count(api.clients);
    return total == null
        ? null
        : total >= 500
        ? '≥$total'
        : '$total';
  }

  Future<int?> _count<T>(Future<List<T>> Function()? fetch) async {
    if (fetch == null) return null;
    try {
      return (await fetch()).length;
    } catch (_) {
      return null;
    }
  }

  Future<List<ControlOrder>?> _fetch(
    Future<List<ControlOrder>> Function()? fetch,
  ) async {
    if (fetch == null) return null;
    try {
      return await fetch();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<DashboardSummary?>(
    key: ObjectKey(_summary),
    future: _summary,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                onPressed: () => setState(_load),
                icon: const Icon(Icons.refresh),
                tooltip: Strings.of(context)['refresh'],
              ),
            ),
            const Expanded(
              child: AccessDeniedScreen(key: Key('dashboard-forbidden')),
            ),
          ],
        );
      }
      return _overview(context, snapshot.data);
    },
  );

  Widget _overview(BuildContext context, DashboardSummary? summary) {
    final asOf = summary?.asOf ?? _asOf;
    final report = summary == null
        ? null
        : summarizeBuckets(summary.buckets, _period.$1, _period.$2);
    final s = Strings.of(context);
    final desktop = MediaQuery.sizeOf(context).width >= 960;
    final chips = [
      for (var i = 0; i < _periods.length; i++)
        ChoiceChip(
          key: Key(_periods[i].$3),
          showCheckmark: false,
          label: Text(s[_periods[i].$4]),
          selected: _periodIndex == i,
          onSelected: (_) => setState(() => _periodIndex = i),
        ),
    ];
    final range = Text(
      _rangeLabel(asOf),
      key: const Key('period-range'),
      style: Theme.of(context).textTheme.bodySmall,
    );
    final refresh = IconButton(
      key: const Key('overview-refresh'),
      onPressed: () => setState(_load),
      icon: const Icon(Icons.refresh),
      tooltip: s['refresh'],
    );
    final charts = <Widget>[
      FutureBuilder<List<ControlOrder>?>(
        future: _orders,
        builder: (context, snapshot) => _Charts(
          orders: snapshot.data,
          period: _period,
          now: asOf,
          report: report,
          loaded: snapshot.connectionState == ConnectionState.done,
        ),
      ),
      const SizedBox(height: ZSpace.md),
    ];
    return ListView(
      key: const Key('overview-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        if (!desktop)
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(spacing: ZSpace.xs, children: chips),
                ),
              ),
              Flexible(child: range),
              refresh,
            ],
          )
        else
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ...chips,
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: ZangarColors.of(context).card,
                  border: Border.all(color: ZangarColors.of(context).outline),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 16),
                    const SizedBox(width: ZSpace.sm),
                    Flexible(child: range),
                  ],
                ),
              ),
              refresh,
            ],
          ),
        const SizedBox(height: ZSpace.md),
        FutureBuilder<List<ControlOrder>?>(
          future: _orders,
          builder: (context, snapshot) => _Kpis(
            ordersFuture: snapshot,
            attention: summary?.needsAttention,
            clients: _clients,
            partners: _partners,
            period: _period,
            now: asOf,
            report: report,
            onOrders: widget.onOrders,
          ),
        ),
        const SizedBox(height: ZSpace.md),
        if (desktop) ...charts,
        Text(s['dashQueues'], style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: ZSpace.sm),
        LayoutBuilder(
          builder: (context, bounds) {
            final cardWidth = bounds.maxWidth >= 640
                ? (bounds.maxWidth - ZSpace.md) / 2
                : bounds.maxWidth;
            return Wrap(
              spacing: ZSpace.md,
              runSpacing: ZSpace.md,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: _QueueSummary(
                    key: const Key('overview-disputes'),
                    title: s['queue'],
                    icon: Icons.flag_outlined,
                    count: _disputes,
                    limit: 200,
                    onTap: widget.onDisputes,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: _QueueSummary(
                    key: const Key('overview-support'),
                    title: s['supportQueue'],
                    icon: Icons.support_agent_outlined,
                    count: _support,
                    limit: 100,
                    onTap: widget.onSupport,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: ZSpace.md),
        if (!desktop) ...charts,
        FutureBuilder<List<ControlOrder>?>(
          future: _orders,
          builder: (context, snapshot) => _LatestOrders(
            orders: snapshot.data,
            loaded: snapshot.connectionState == ConnectionState.done,
            onTap: widget.onOrders,
          ),
        ),
      ],
    );
  }
}

class _Kpis extends StatelessWidget {
  const _Kpis({
    required this.ordersFuture,
    required this.attention,
    required this.clients,
    required this.partners,
    required this.period,
    required this.now,
    required this.report,
    this.onOrders,
  });

  final AsyncSnapshot<List<ControlOrder>?> ordersFuture;
  final DateTime now;
  final DashboardPeriod? report;
  final Future<String?> clients;
  final Future<String?> partners;
  final int? attention;

  /// (length in days, days ago) — see OverviewScreen._periods.
  final (int, int) period;
  final VoidCallback? onOrders;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final orders = ordersFuture.data;
    final counts = report != null
        ? (current: report!.current, previous: report!.previous)
        : orders == null
        ? null
        : periodCounts(orders, period.$1, period.$2, now);
    final capped = report == null && orders != null && orders.length >= 200;
    final problems =
        attention ??
        (orders == null ? null : problemOrders(orders, now).length);
    final t = Theme.of(context).textTheme;
    Widget card(
      String label,
      IconData icon,
      Widget value, {
      VoidCallback? onTap,
    }) => ZCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFF7939E4).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 19, color: const Color(0xFF7939E4)),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Text(
                  label,
                  style: t.bodyMedium?.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                  maxLines: 2,
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(fit: BoxFit.scaleDown, child: value),
          ),
        ],
      ),
    );
    Widget countValue(Future<String?> future) => FutureBuilder<String?>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const ZSkeleton(width: 56, height: 28);
        }
        final v = snapshot.data;
        if (v == null) {
          return Text(s['overviewUnavailable'], style: t.bodyMedium);
        }
        return Text(v, style: t.headlineMedium);
      },
    );
    Widget plainValue(int? v) {
      if (report == null &&
          ordersFuture.connectionState != ConnectionState.done) {
        return const ZSkeleton(width: 56, height: 28);
      }
      if (v == null) return Text(s['overviewUnavailable'], style: t.bodyMedium);
      return Text(capped ? '≥$v' : '$v', style: t.headlineMedium);
    }

    Widget ordersValue() {
      if (report == null &&
          ordersFuture.connectionState != ConnectionState.done) {
        return const ZSkeleton(width: 56, height: 28);
      }
      if (counts == null) {
        return Text(s['overviewUnavailable'], style: t.bodyMedium);
      }
      final delta = !capped && counts.previous > 0
          ? ((counts.current - counts.previous) / counts.previous * 100).round()
          : null;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            capped ? '≥${counts.current}' : '${counts.current}',
            key: const Key('dash-orders-count'),
            style: t.headlineMedium,
          ),
          if (delta != null) ...[
            const SizedBox(width: ZSpace.xs),
            Icon(
              delta >= 0 ? Icons.arrow_upward : Icons.arrow_downward,
              size: 15,
              color: delta >= 0
                  ? const Color(0xFF16A34A)
                  : ZangarColors.of(context).danger,
            ),
            Text(
              '$delta%',
              style: t.bodySmall?.copyWith(
                color: delta >= 0
                    ? const Color(0xFF16A34A)
                    : ZangarColors.of(context).danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      );
    }

    Widget ordersCard() => card(
      s['tabOrders'],
      Icons.receipt_long_outlined,
      ordersValue(),
      onTap: onOrders,
    );
    Widget clientsCard() =>
        card(s['tabClients'], Icons.people_outline, countValue(clients));
    Widget businessCard() =>
        card(s['tabBusiness'], Icons.business_outlined, countValue(partners));
    Widget problemsCard() => card(
      s['dashNeedsAttention'],
      Icons.warning_amber_outlined,
      plainValue(problems),
      onTap: onOrders,
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final perRow = bounds.maxWidth >= 980
            ? 4
            : bounds.maxWidth >= 560
            ? 2
            : 1;
        final width = (bounds.maxWidth - ZSpace.md * (perRow - 1)) / perRow;
        return Wrap(
          spacing: ZSpace.md,
          runSpacing: ZSpace.md,
          children: [
            SizedBox(width: width, child: ordersCard()),
            SizedBox(width: width, child: clientsCard()),
            SizedBox(width: width, child: businessCard()),
            SizedBox(width: width, child: problemsCard()),
          ],
        );
      },
    );
  }
}

/// Share of [total] as «74,5%» (comma decimal for RU/KK, dot for EN — ref 060 style).
String _percent(Strings s, int value, int total) {
  if (total == 0) return '0%';
  final raw = (value * 100 / total).toStringAsFixed(1);
  return '${s.lang == 'en' ? raw : raw.replaceAll('.', ',')}%';
}

class _Charts extends StatelessWidget {
  const _Charts({
    required this.orders,
    required this.loaded,
    required this.period,
    required this.now,
    required this.report,
  });
  final (int, int) period;
  final DateTime now;
  final DashboardPeriod? report;
  final List<ControlOrder>? orders;
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    if (report == null && !loaded) {
      return const ZCard(
        child: SizedBox(height: 120, child: ZSkeleton(height: 96)),
      );
    }
    final list = orders ?? const <ControlOrder>[];
    if (report == null && orders == null) {
      return ZCard(
        key: const Key('dash-charts-unavailable'),
        child: Text(s['overviewUnavailable'], style: t.bodyMedium),
      );
    }
    final series = dashboardSeries(list, period.$1, period.$2, now);
    final days = report?.buckets ?? series.buckets;
    final counts = report?.statuses ?? statusCounts(series.orders);
    final range = dashboardDates(now, period.$1, period.$2);
    Color colorFor(String status) => switch (orderStatusKind(status)) {
      ZStatusKind.pending => z.pending.fg,
      ZStatusKind.confirmed => const Color(0xFF7939E4),
      ZStatusKind.success => const Color(0xFF2FA46E),
      ZStatusKind.declined => const Color(0xFF9AA1AD),
      ZStatusKind.danger => z.danger,
      ZStatusKind.neutral => z.muted,
    };
    String fmtDay(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
    final dynamics = ZCard(
      key: const Key('dash-dynamics'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(s['dashDynamics'], style: t.titleMedium)),
              Container(
                width: 9,
                height: 9,
                decoration: const BoxDecoration(
                  color: Color(0xFF7939E4),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(s['tabOrders'], style: t.bodySmall),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          if (report == null && list.length >= 200)
            Text(s['dashCap'], style: t.bodySmall),
          if (counts.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else ...[
            SizedBox(
              height: 132,
              child: CustomPaint(
                painter: _DynamicsPainter(days, z.outline),
                size: Size.infinite,
              ),
            ),
            const SizedBox(height: ZSpace.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  period.$1 == 1 ? '00:00' : fmtDay(range.start),
                  style: t.bodySmall,
                ),
                Text(
                  period.$1 == 1 ? '23:00' : fmtDay(range.end),
                  style: t.bodySmall,
                ),
              ],
            ),
          ],
        ],
      ),
    );
    final statuses = ZCard(
      key: const Key('dash-statuses'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['dashStatuses'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (counts.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else ...[
            LayoutBuilder(
              builder: (context, bounds) {
                final compact =
                    bounds.maxWidth < 340 ||
                    MediaQuery.textScalerOf(context).scale(16) > 20;
                return Flex(
                  direction: compact ? Axis.vertical : Axis.horizontal,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 132,
                      height: 132,
                      child: CustomPaint(
                        painter: _DonutPainter(
                          [
                            for (final e in counts.entries)
                              (colorFor(e.key), e.value),
                          ],
                          totalLabel: s['dashTotal'],
                          ink: t.titleLarge?.color ?? z.ink,
                          muted: z.muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: ZSpace.md, height: ZSpace.md),
                    Flexible(
                      flex: compact ? 0 : 1,
                      child: Column(
                        children: [
                          for (final entry in counts.entries)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: colorFor(entry.key),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: ZSpace.sm),
                                  Expanded(
                                    child: Text(
                                      orderStatusLabel(s, entry.key),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    '${entry.value}',
                                    style: t.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: ZSpace.sm),
                                  SizedBox(
                                    width: 52,
                                    child: Text(
                                      _percent(
                                        s,
                                        entry.value,
                                        counts.values.fold<int>(
                                          0,
                                          (a, b) => a + b,
                                        ),
                                      ),
                                      textAlign: TextAlign.right,
                                      style: t.bodySmall?.copyWith(
                                        color: z.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        if (bounds.maxWidth < 900) {
          return Column(
            children: [
              dynamics,
              const SizedBox(height: ZSpace.md),
              statuses,
            ],
          );
        }
        final width = (bounds.maxWidth - ZSpace.md) * .58;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: width, child: dynamics),
            SizedBox(width: ZSpace.md),
            Expanded(child: statuses),
          ],
        );
      },
    );
  }
}

/// Smooth area chart of daily order counts (ref 060 «Динамика заказов»): violet line,
/// gradient fill, light gridlines, and the maximum point marked with its value.
class _DynamicsPainter extends CustomPainter {
  const _DynamicsPainter(this.values, this.gridColor);
  final List<int> values;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0) return;
    final grid = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    for (var i = 1; i <= 3; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final maxV = values.fold<int>(0, (a, b) => a > b ? a : b);
    if (maxV == 0) {
      canvas.drawLine(
        Offset(0, size.height - 1),
        Offset(size.width, size.height - 1),
        grid,
      );
      return;
    }
    Offset point(int i) {
      final x = values.length == 1
          ? size.width / 2
          : size.width * i / (values.length - 1);
      final y = size.height - 8 - (values[i] / maxV) * (size.height - 34);
      return Offset(x, y);
    }

    final line = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      final prev = point(i - 1);
      final cur = point(i);
      final mid = Offset((prev.dx + cur.dx) / 2, (prev.dy + cur.dy) / 2);
      line.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
    }
    final last = point(values.length - 1);
    line.lineTo(last.dx, last.dy);
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    final shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF7939E4), Color(0xFF7939E4)],
    ).createShader(Offset.zero & size);
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF7939E4).withValues(alpha: 0.32),
            const Color(0xFF7939E4).withValues(alpha: 0.03),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    var maxIndex = 0;
    for (var i = 1; i < values.length; i++) {
      if (values[i] > values[maxIndex]) maxIndex = i;
    }
    final p = point(maxIndex);
    canvas.drawCircle(p, 5, Paint()..color = const Color(0xFF7939E4));
    canvas.drawCircle(
      p,
      5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final label = TextPainter(
      text: TextSpan(
        text: '${values[maxIndex]}',
        style: const TextStyle(
          color: Color(0xFF7939E4),
          fontSize: 13,
          fontWeight: FontWeight.w700,
          fontFamily: 'Manrope',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(
      canvas,
      Offset(
        (p.dx - label.width / 2).clamp(0, size.width - label.width),
        (p.dy - label.height - 8).clamp(0, size.height),
      ),
    );
  }

  @override
  bool shouldRepaint(_DynamicsPainter old) =>
      old.gridColor != gridColor ||
      old.values.length != values.length ||
      _nibling(old.values, values);

  static bool _nibling(List<int> a, List<int> b) {
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) return true;
    }
    return false;
  }
}

/// Donut of order statuses (ref 060): colored arcs, total in the center.
class _DonutPainter extends CustomPainter {
  const _DonutPainter(
    this.segments, {
    required this.totalLabel,
    required this.ink,
    required this.muted,
  });
  final List<(Color, int)> segments;
  final String totalLabel;
  final Color ink;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold<int>(0, (a, e) => a + e.$2);
    if (total == 0) return;
    final radius = size.shortestSide / 2 - 15;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: radius,
    );
    var start = -3.141592653589793 / 2;
    final gap = segments.length > 1 ? 0.03 : 0.0;
    for (final (color, value) in segments) {
      final sweep = 6.283185307179586 * value / total;
      canvas.drawArc(
        rect,
        start,
        sweep - gap,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 24
          ..strokeCap = StrokeCap.butt,
      );
      start += sweep;
    }
    final totalPainter = TextPainter(
      text: TextSpan(
        text: '$total',
        style: TextStyle(
          color: ink,
          fontSize: 21,
          fontWeight: FontWeight.w800,
          fontFamily: 'Manrope',
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: size.width);
    final labelPainter = TextPainter(
      text: TextSpan(
        text: totalLabel,
        style: TextStyle(color: muted, fontSize: 11, fontFamily: 'Manrope'),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: size.width);
    final cy = size.height / 2;
    totalPainter.paint(
      canvas,
      Offset(
        (size.width - totalPainter.width) / 2,
        cy - totalPainter.height / 2 - 8,
      ),
    );
    labelPainter.paint(
      canvas,
      Offset(
        (size.width - labelPainter.width) / 2,
        cy + totalPainter.height / 2 - 6,
      ),
    );
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.totalLabel != totalLabel ||
      old.segments.length != segments.length ||
      _differs(old.segments, segments);

  static bool _differs(List<(Color, int)> a, List<(Color, int)> b) {
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) return true;
    }
    return false;
  }
}

class _LatestOrders extends StatelessWidget {
  const _LatestOrders({required this.orders, required this.loaded, this.onTap});
  final List<ControlOrder>? orders;
  final bool loaded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    if (!loaded) return const ZCard(child: ZSkeleton(height: 96));
    final list = orders;
    if (list == null) {
      return ZCard(
        key: const Key('dash-latest-unavailable'),
        child: Text(s['overviewUnavailable'], style: t.bodyMedium),
      );
    }
    final latest = latestOrders(list, 5);
    return ZCard(
      key: const Key('dash-latest'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(s['dashLatest'], style: t.titleMedium)),
              if (onTap != null)
                TextButton(onPressed: onTap, child: Text(s['dashAllOrders'])),
            ],
          ),
          if (latest.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else
            for (final o in latest)
              InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFF7939E4)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.build_outlined,
                          size: 20,
                          color: Color(0xFF7939E4),
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              o.serviceTitle,
                              style: t.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${o.partnerName} · ${_fmt(o.slot)}',
                              style: t.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      ZStatusBadge(
                        kind: orderStatusKind(o.status),
                        label: orderStatusLabel(s, o.status),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
}

class _QueueSummary extends StatelessWidget {
  const _QueueSummary({
    super.key,
    required this.title,
    required this.icon,
    required this.count,
    required this.limit,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Future<int?> count;
  final int limit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    return ZCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: t.titleMedium)),
              const SizedBox(width: ZSpace.sm),
              Icon(icon, color: colors.primary),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          FutureBuilder<int?>(
            future: count,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const ZSkeleton(width: 48);
              }
              final value = snapshot.data;
              if (value == null) {
                return Text(
                  s['overviewUnavailable'],
                  style: t.bodyMedium?.copyWith(color: colors.muted),
                );
              }
              return Text(
                value >= limit ? '≥$value' : '$value',
                style: t.headlineMedium,
              );
            },
          ),
        ],
      ),
    );
  }
}
