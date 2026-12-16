import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import '../orders/orders_api.dart';
import '../shell/overview_stats.dart';
import 'access_denied_screen.dart';
import 'orders_screen.dart' show orderStatusKind, orderStatusLabel;
import 'strings.dart';

/// Analytics section (slots 088-089, honest partial): aggregates computed over the
/// already-loaded newest-first control samples (orders ≤200, payments ≤500).
/// The references' period ranges, previous-period deltas, registered-user counts
/// and export have no backend source and are not faked; the sample limits are
/// stated on screen. Slots 090-096 (clients/business/specialists/services/
/// retention/reports breakdowns) stay blocked in the matrix.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, required this.api, this.catalog, this.onGoHome, this.onGoSettings});
  final ControlOrdersApi api;
  final CatalogApi? catalog;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoSettings;

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  List<ControlOrder>? _orders;
  List<ControlPayment> _payments = const [];
  Map<String, String> _categoryNames = const {};
  Map<String, String> _cityNames = const {};
  Object? _error;
  bool _loading = true;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load(Strings.of(context).lang);
    }
  }

  Future<void> _load(String lang) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await widget.api.list();
      List<ControlPayment> payments = const [];
      try {
        payments = await widget.api.payments();
      } catch (_) {
        payments = const [];
      }
      var categories = const <String, String>{};
      var cities = const <String, String>{};
      final catalog = widget.catalog;
      if (catalog != null) {
        try {
          final cats = await catalog.categories();
          categories = {for (final c in cats) c.id: c.title(lang)};
          final list = await catalog.cities(lang);
          cities = {for (final c in list) c.slug: c.name};
        } catch (_) {
          categories = const {};
          cities = const {};
        }
      }
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _payments = payments;
        _categoryNames = categories;
        _cityNames = cities;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  static String _money(int v) {
    final digits = v.abs().toString();
    final buf = StringBuffer(v < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(' ');
      buf.write(digits[i]);
    }
    return '$buf ₸';
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final orders = _orders;
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['tabAnalytics'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(s['anaSubtitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(color: z.muted)),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('ana-refresh'),
                  tooltip: s['refresh'],
                  onPressed: _loading ? null : () => _load(s.lang),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading && orders == null
                ? ListView(
                    padding: const EdgeInsets.all(ZSpace.md),
                    children: [
                      for (var i = 0; i < 3; i++)
                        const Padding(padding: EdgeInsets.only(bottom: ZSpace.md), child: ZSkeleton(height: 96)),
                    ],
                  )
                : (_error != null && orders == null)
                ? _errorBody(s)
                : _body(s, orders ?? const []),
          ),
        ],
      ),
    );
  }

  Widget _errorBody(Strings s) {
    final e = _error;
    if (e != null && e.toString().contains('403')) {
      return AccessDeniedScreen(key: const Key('forbidden'), onHome: widget.onGoHome, onSettings: widget.onGoSettings);
    }
    return ZErrorState(
      key: const Key('ana-error'),
      title: s['dirFailed'],
      message: s['dirFailed'],
      retryLabel: s['retry'],
      onRetry: () => _load(s.lang),
    );
  }

  Widget _kpi(String key, String label, String value, IconData icon, Color tint) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.md),
      child: SizedBox(
        width: 230,
        child: ZCard(
          key: Key(key),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: tint.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, size: 21, color: tint),
              ),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: t.bodySmall?.copyWith(color: z.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(value, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _barRow(String label, int count, int max, int total) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final frac = max <= 0 ? 0.0 : count / max;
    final share = total <= 0 ? 0 : (count * 100 / total).round();
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.xs),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(label, style: t.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            flex: 4,
            child: LayoutBuilder(
              builder: (context, bounds) => Container(
                height: 10,
                decoration: BoxDecoration(
                  color: z.outline.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: bounds.maxWidth * frac.clamp(0.0, 1.0),
                    height: 10,
                    decoration: BoxDecoration(
                      color: const Color(0xFF7939E4),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          SizedBox(
            width: 92,
            child: Text('$count · $share%', style: t.bodySmall?.copyWith(color: z.muted), textAlign: TextAlign.end, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }

  Widget _body(Strings s, List<ControlOrder> orders) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final now = DateTime.now();
    final days = dailyCounts(orders, 14, now);
    final counts = statusCounts(orders);
    final completed = orders.where((o) => o.status == 'completed').length;
    final doneShare = orders.isEmpty ? 0 : (completed * 100 / orders.length).round();
    final gmv = orders.where((o) => o.status == 'completed').fold<int>(0, (a, o) => a + (o.priceFrom ?? 0));
    final paidOk = _payments.where((p) => p.status == 'succeeded').fold<int>(0, (a, p) => a + p.amountTenge);

    final byCity = <String, int>{};
    final byCategory = <String, int>{};
    final byPartner = <String, int>{};
    for (final o in orders) {
      byCity[o.city ?? '—'] = (byCity[o.city ?? '—'] ?? 0) + 1;
      final cat = o.categoryId == null ? '—' : (_categoryNames[o.categoryId] ?? o.categoryId!);
      byCategory[cat] = (byCategory[cat] ?? 0) + 1;
      byPartner[o.partnerName] = (byPartner[o.partnerName] ?? 0) + 1;
    }
    List<MapEntry<String, int>> top(Map<String, int> m, int n) {
      final entries = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      return entries.take(n).toList();
    }

    Color colorFor(String status) => switch (orderStatusKind(status)) {
          ZStatusKind.pending => z.pending.fg,
          ZStatusKind.confirmed => const Color(0xFF7939E4),
          ZStatusKind.success => const Color(0xFF2FA46E),
          ZStatusKind.declined => const Color(0xFF9AA1AD),
          ZStatusKind.danger => z.danger,
          ZStatusKind.neutral => z.muted,
        };

    final anchor = orders.isEmpty
        ? now
        : orders.map((o) => DateTime(o.createdAt.year, o.createdAt.month, o.createdAt.day)).reduce((a, b) => a.isAfter(b) ? a : b);
    String fmtDay(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';

    final dynamics = ZCard(
      key: const Key('ana-dynamics'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['anaDynamics'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (orders.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else ...[
            SizedBox(
              height: 140,
              child: CustomPaint(painter: _AreaPainter(days), size: Size.infinite),
            ),
            const SizedBox(height: ZSpace.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: Text(fmtDay(anchor.subtract(const Duration(days: 13))), style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                Flexible(child: Text(fmtDay(anchor), style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end)),
              ],
            ),
          ],
        ],
      ),
    );

    final byStatus = ZCard(
      key: const Key('ana-by-status'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['anaByStatus'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (counts.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 132,
                  height: 132,
                  child: CustomPaint(
                    painter: _DonutPainter([
                      for (final e in counts.entries) (colorFor(e.key), e.value),
                    ]),
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final e in counts.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(color: colorFor(e.key), shape: BoxShape.circle),
                              ),
                              const SizedBox(width: ZSpace.xs),
                              Expanded(flex: 3, child: Text(orderStatusLabel(s, e.key), style: t.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
                              Flexible(
                                flex: 2,
                                child: Text(
                                  '${e.value} · ${orders.isEmpty ? 0 : (e.value * 100 / orders.length).round()}%',
                                  style: t.bodySmall?.copyWith(color: z.muted),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );

    Widget barsCard(String key, String titleKey, List<MapEntry<String, int>> rows, String Function(String) label) {
      final maxCount = rows.isEmpty ? 0 : rows.first.value;
      return ZCard(
        key: Key(key),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s[titleKey], style: t.titleMedium),
            const SizedBox(height: ZSpace.md),
            if (rows.isEmpty)
              Text(s['dashNoOrders'], style: t.bodyMedium)
            else
              for (final e in rows) _barRow(label(e.key), e.value, maxCount, orders.length),
          ],
        ),
      );
    }

    final byCities = barsCard('ana-by-cities', 'anaByCities', top(byCity, 8), (slug) => _cityNames[slug] ?? slug);
    final byCategories = barsCard('ana-by-categories', 'anaByCategories', top(byCategory, 8), (name) => name);
    final topPartners = barsCard('ana-top-partners', 'anaTopPartners', top(byPartner, 8), (name) => name);

    return ListView(
      key: const Key('ana-scroll'),
      padding: EdgeInsets.zero,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, 0),
          child: Row(
            children: [
              _kpi('kpi-ana-orders', s['anaOrders'], '${orders.length}', Icons.receipt_long_outlined, const Color(0xFF7939E4)),
              _kpi('kpi-ana-done', s['anaDoneShare'], '$doneShare%', Icons.check_circle_outline, const Color(0xFF2FA46E)),
              _kpi('kpi-ana-gmv', s['anaGmv'], _money(gmv), Icons.payments_outlined, const Color(0xFF7939E4)),
              _kpi('kpi-ana-paid', s['anaPaymentsOk'], _money(paidOk), Icons.account_balance_wallet_outlined, const Color(0xFF2FA46E)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              dynamics,
              const SizedBox(height: ZSpace.md),
              LayoutBuilder(
                builder: (context, bounds) {
                  if (bounds.maxWidth >= 900) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: byStatus),
                        const SizedBox(width: ZSpace.md),
                        Expanded(child: byCities),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      byStatus,
                      const SizedBox(height: ZSpace.md),
                      byCities,
                    ],
                  );
                },
              ),
              const SizedBox(height: ZSpace.md),
              byCategories,
              const SizedBox(height: ZSpace.md),
              topPartners,
              const SizedBox(height: ZSpace.md),
              Text(s['anaNote'], key: const Key('ana-note'), style: t.bodySmall?.copyWith(color: z.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

class _AreaPainter extends CustomPainter {
  _AreaPainter(this.values);
  final List<int> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;
    final maxV = math.max(1, values.reduce(math.max));
    final stepX = values.length == 1 ? size.width : size.width / (values.length - 1);
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(i * stepX, size.height - (values[i] / maxV) * (size.height - 8) - 4),
    ];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    const violet = Color(0xFF7939E4);
    canvas.drawPath(fill, Paint()..color = violet.withValues(alpha: 0.18));
    canvas.drawPath(
      line,
      Paint()
        ..color = violet
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_AreaPainter old) => old.values != values;
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments);
  final List<(Color, int)> segments;

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold<int>(0, (a, e) => a + e.$2);
    if (total <= 0) return;
    final rect = Offset.zero & size;
    var start = -math.pi / 2;
    for (final (color, value) in segments) {
      final sweep = (value / total) * 2 * math.pi;
      canvas.drawArc(
        rect.deflate(14),
        start,
        sweep,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 20,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.segments != segments;
}
