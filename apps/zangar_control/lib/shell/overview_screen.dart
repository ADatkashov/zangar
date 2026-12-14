import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../catalog/catalog_api.dart';
import '../disputes/disputes_api.dart';
import '../orders/orders_api.dart';
import '../partners/partners_api.dart';
import '../support/support_api.dart';
import '../ui/orders_screen.dart' show orderStatusKind, orderStatusLabel;
import '../ui/strings.dart';
import 'overview_stats.dart';

/// Dashboard (slot 006): KPIs and attention queues from the existing control lists.
/// There is no aggregate endpoint yet, so counts are computed over the fetched lists
/// and stay honest lower bounds at the server cap (see overview_stats.dart).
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
  late Future<int?> _clients;
  late Future<int?> _partners;
  int _periodDays = 7;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _disputes = _count(widget.disputes.open);
    _support = _count(widget.support.open);
    _orders = _fetch(widget.orders?.list);
    _clients = _count(widget.catalog?.clients);
    _partners = _count(widget.partners?.partners);
  }

  Future<int?> _count<T>(Future<List<T>> Function()? fetch) async {
    if (fetch == null) return null;
    try {
      return (await fetch()).length;
    } catch (_) {
      return null;
    }
  }

  Future<List<ControlOrder>?> _fetch(Future<List<ControlOrder>> Function()? fetch) async {
    if (fetch == null) return null;
    try {
      return await fetch();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return ListView(
      key: const Key('overview-scroll'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (days, key, labelKey) in [(1, 'period-today', 'periodToday'), (7, 'period-week', 'periodWeek'), (30, 'period-month', 'periodMonth')])
                      Padding(
                        padding: const EdgeInsets.only(right: ZSpace.xs),
                        child: ChoiceChip(
                          key: Key(key),
                          label: Text(s[labelKey]),
                          selected: _periodDays == days,
                          onSelected: (_) => setState(() => _periodDays = days),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            IconButton(
              key: const Key('overview-refresh'),
              onPressed: () => setState(_load),
              icon: const Icon(Icons.refresh),
              tooltip: s['refresh'],
            ),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        FutureBuilder<List<ControlOrder>?>(
          future: _orders,
          builder: (context, snapshot) => _Kpis(
            ordersFuture: snapshot,
            clients: _clients,
            partners: _partners,
            periodDays: _periodDays,
            onOrders: widget.onOrders,
          ),
        ),
        const SizedBox(height: ZSpace.md),
        Text(s['dashQueues'], style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: ZSpace.sm),
        LayoutBuilder(
          builder: (context, bounds) {
            final cardWidth = bounds.maxWidth >= 640 ? (bounds.maxWidth - ZSpace.md) / 2 : bounds.maxWidth;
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
        FutureBuilder<List<ControlOrder>?>(
          future: _orders,
          builder: (context, snapshot) => _Charts(orders: snapshot.data, loaded: snapshot.connectionState == ConnectionState.done),
        ),
        const SizedBox(height: ZSpace.md),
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
  const _Kpis({required this.ordersFuture, required this.clients, required this.partners, required this.periodDays, this.onOrders});

  final AsyncSnapshot<List<ControlOrder>?> ordersFuture;
  final Future<int?> clients;
  final Future<int?> partners;
  final int periodDays;
  final VoidCallback? onOrders;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final now = DateTime.now();
    final orders = ordersFuture.data;
    final inPeriod = orders == null ? null : ordersInPeriod(orders, periodDays, now);
    final problems = orders == null ? null : problemOrders(orders, now).length;
    final t = Theme.of(context).textTheme;
    Widget card(String label, IconData icon, Widget value, {VoidCallback? onTap}) => ZCard(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: const Color(0xFF7939E4).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
                    child: Icon(icon, size: 19, color: const Color(0xFF7939E4)),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: Theme.of(context).textTheme.bodySmall?.color), maxLines: 2)),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              value,
            ],
          ),
        );
    Widget countValue(Future<int?> future, {int? limit}) => FutureBuilder<int?>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return const ZSkeleton(width: 56, height: 28);
            final v = snapshot.data;
            if (v == null) return Text(s['overviewUnavailable'], style: t.bodyMedium);
            return Text(limit != null && v >= limit ? '≥$v' : '$v', style: t.headlineMedium);
          },
        );
    Widget plainValue(int? v) {
      if (ordersFuture.connectionState != ConnectionState.done) return const ZSkeleton(width: 56, height: 28);
      if (v == null) return Text(s['overviewUnavailable'], style: t.bodyMedium);
      return Text('$v', style: t.headlineMedium);
    }
    Widget ordersCard() => card(s['tabOrders'], Icons.receipt_long_outlined, plainValue(inPeriod?.length), onTap: onOrders);
    Widget clientsCard() => card(s['tabClients'], Icons.people_outline, countValue(clients, limit: 200));
    Widget businessCard() => card(s['tabBusiness'], Icons.business_outlined, countValue(partners, limit: 200));
    Widget problemsCard() => card(s['dashNeedsAttention'], Icons.warning_amber_outlined, plainValue(problems), onTap: onOrders);
    return LayoutBuilder(
      builder: (context, bounds) {
        final perRow = bounds.maxWidth >= 980 ? 4 : bounds.maxWidth >= 560 ? 2 : 1;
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

class _Charts extends StatelessWidget {
  const _Charts({required this.orders, required this.loaded});
  final List<ControlOrder>? orders;
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    if (!loaded) {
      return const ZCard(child: SizedBox(height: 120, child: ZSkeleton(height: 96)));
    }
    final list = orders;
    if (list == null) {
      return ZCard(
        key: const Key('dash-charts-unavailable'),
        child: Text(s['overviewUnavailable'], style: t.bodyMedium),
      );
    }
    final days = dailyCounts(list, 14, DateTime.now());
    final maxDay = days.fold<int>(0, (a, b) => a > b ? a : b);
    final counts = statusCounts(list);
    Color colorFor(String status) => switch (orderStatusKind(status)) {
          ZStatusKind.pending => z.pending.fg,
          ZStatusKind.confirmed => const Color(0xFF7939E4),
          ZStatusKind.success => const Color(0xFF2FA46E),
          ZStatusKind.declined => const Color(0xFF9AA1AD),
          ZStatusKind.danger => z.danger,
          ZStatusKind.neutral => z.muted,
        };
    final dynamics = ZCard(
      key: const Key('dash-dynamics'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s['dashDynamics'], style: t.titleMedium),
          const SizedBox(height: ZSpace.md),
          if (list.isEmpty)
            Text(s['dashNoOrders'], style: t.bodyMedium)
          else ...[
            SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final value in days)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Container(
                          height: maxDay == 0 ? 2 : 4 + (value / maxDay) * 112,
                          decoration: BoxDecoration(
                            color: const Color(0xFF7939E4),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('${days.length}d', style: t.bodySmall),
                Text(s['tabOrders'], style: t.bodySmall),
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
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Row(
                children: [
                  for (final entry in counts.entries)
                    Expanded(
                      flex: entry.value,
                      child: Container(height: 14, color: colorFor(entry.key)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.md),
            for (final entry in counts.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: colorFor(entry.key), shape: BoxShape.circle)),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(child: Text(orderStatusLabel(s, entry.key))),
                    Text('${entry.value}', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        if (bounds.maxWidth < 900) {
          return Column(children: [dynamics, const SizedBox(height: ZSpace.md), statuses]);
        }
        final width = (bounds.maxWidth - ZSpace.md) / 2;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: width, child: dynamics),
            SizedBox(width: ZSpace.md),
            SizedBox(width: width, child: statuses),
          ],
        );
      },
    );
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
      return ZCard(key: const Key('dash-latest-unavailable'), child: Text(s['overviewUnavailable'], style: t.bodyMedium));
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
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(o.serviceTitle, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                            Text('${o.partnerName} · ${_fmt(o.slot)}', style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                      const SizedBox(width: ZSpace.sm),
                      ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status)),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  static String _fmt(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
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
