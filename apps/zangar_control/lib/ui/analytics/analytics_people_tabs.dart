import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_sample.dart';
import '../../orders/orders_api.dart';
import '../section_layout.dart';
import '../strings.dart';
import 'analytics_widgets.dart';

/// Clients tab (slot 090): aggregates over the loaded clients list.
class AnalyticsClientsTab extends StatelessWidget {
  const AnalyticsClientsTab({super.key, required this.sample});
  final AnalyticsSample sample;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final clients = [...sample.clients]
      ..sort((a, b) => b.orders.compareTo(a.orders));
    final repeat = clients.isEmpty
        ? 0
        : (clients.where((c) => c.orders > 1).length * 100 / clients.length)
              .round();
    final totalOrders = clients.fold<int>(0, (a, c) => a + c.orders);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiStrip(
          children: [
            anaKpi(
              context,
              'kpi-ana-clients',
              s['anaClientsCount'],
              '${clients.length}',
              Icons.people_outline,
              anaViolet,
            ),
            anaKpi(
              context,
              'kpi-ana-client-orders',
              s['anaOrders'],
              '$totalOrders',
              Icons.receipt_long_outlined,
              anaViolet,
            ),
            anaKpi(
              context,
              'kpi-ana-repeat',
              s['anaRepeatShare'],
              '$repeat%',
              Icons.replay_outlined,
              anaGreen,
            ),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        ZCard(
          key: const Key('ana-top-clients'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s['anaTopClients'], style: t.titleMedium),
              const SizedBox(height: ZSpace.md),
              if (clients.isEmpty)
                Text(s['dashNoOrders'], style: t.bodyMedium)
              else
                for (final c in clients.take(10))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.displayName?.trim().isNotEmpty == true
                                ? c.displayName!
                                : s['clientNoName'],
                            style: t.bodyMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (c.lastOrderAt != null)
                          Flexible(
                            child: Text(
                              formatWhen(s.lang, c.lastOrderAt!),
                              style: t.bodySmall?.copyWith(color: z.muted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        const SizedBox(width: ZSpace.sm),
                        Flexible(
                          child: Text(
                            '${c.orders}',
                            style: t.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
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
    );
  }
}

/// Business tab (slot 091): companies, services coverage, cities and order share.
class AnalyticsBusinessTab extends StatelessWidget {
  const AnalyticsBusinessTab({
    super.key,
    required this.sample,
    required this.orders,
  });
  final AnalyticsSample sample;
  final List<ControlOrder> orders;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final partners = sample.partners;
    final now = DateTime.now();
    final withServices = partners.where((p) => p.servicesCount > 0).length;
    final fresh = partners
        .where(
          (p) =>
              p.createdAt != null &&
              !p.createdAt!.isBefore(now.subtract(const Duration(days: 7))),
        )
        .length;
    final byCity = <String, int>{};
    for (final p in partners) {
      final slug = (p.city ?? '').isEmpty ? '—' : p.city!;
      byCity[slug] = (byCity[slug] ?? 0) + 1;
    }
    final byPartner = <String, int>{};
    for (final o in orders) {
      byPartner[o.partnerName] = (byPartner[o.partnerName] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiStrip(
          children: [
            anaKpi(
              context,
              'kpi-ana-companies',
              s['anaCompanies'],
              '${partners.length}',
              Icons.business_outlined,
              anaViolet,
            ),
            anaKpi(
              context,
              'kpi-ana-with-services',
              s['anaWithServices'],
              '$withServices',
              Icons.handyman_outlined,
              anaGreen,
            ),
            anaKpi(
              context,
              'kpi-ana-new7',
              s['anaNew7'],
              '$fresh',
              Icons.auto_awesome_outlined,
              anaViolet,
            ),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        AnaGroupCard(
          key: const Key('ana-by-city-partners'),
          title: s['anaByCityPartners'],
          rows: anaTop(byCity, 8),
          label: (slug) => sample.cityNames[slug] ?? slug,
          total: partners.length,
          emptyText: s['dashNoOrders'],
        ),
        const SizedBox(height: ZSpace.md),
        AnaGroupCard(
          key: const Key('ana-top-partners-tab'),
          title: s['anaTopPartners'],
          rows: anaTop(byPartner, 8),
          label: (name) => name,
          total: orders.length,
          emptyText: s['dashNoOrders'],
        ),
      ],
    );
  }
}

/// Specialists tab (slot 092): totals, linkage, verification and company split.
class AnalyticsSpecialistsTab extends StatelessWidget {
  const AnalyticsSpecialistsTab({super.key, required this.sample});
  final AnalyticsSample sample;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final all = sample.specialists;
    final linked = all.where((g) => g.linked).length;
    final verified = all.where((g) => g.verified).length;
    final byCompany = <String, int>{};
    for (final g in all) {
      byCompany[g.partnerName] = (byCompany[g.partnerName] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiStrip(
          children: [
            anaKpi(
              context,
              'kpi-ana-spec-total',
              s['anaSpecTotal'],
              '${all.length}',
              Icons.badge_outlined,
              anaViolet,
            ),
            anaKpi(
              context,
              'kpi-ana-spec-linked',
              s['anaSpecLinked'],
              '$linked',
              Icons.link,
              anaGreen,
            ),
            anaKpi(
              context,
              'kpi-ana-spec-verified',
              s['anaSpecVerified'],
              '$verified',
              Icons.fact_check_outlined,
              anaAmber,
            ),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        AnaGroupCard(
          key: const Key('ana-by-company'),
          title: s['anaByCompany'],
          rows: anaTop(byCompany, 8),
          label: (name) => name,
          total: all.length,
          emptyText: s['dashNoOrders'],
        ),
      ],
    );
  }
}
