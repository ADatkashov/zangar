import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_sample.dart';
import '../../orders/orders_api.dart';
import '../finance_v31.dart';
import '../strings.dart';
import 'analytics_charts.dart';

/// Clients tab (slot 090): aggregates over the loaded clients list.
class AnalyticsClientsTab extends StatelessWidget {
  const AnalyticsClientsTab({super.key, required this.sample});
  final AnalyticsSample sample;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final clients = [...sample.clients]..sort((a, b) => b.orders.compareTo(a.orders));
    final repeat = clients.isEmpty ? 0 : (clients.where((c) => c.orders > 1).length * 100 / clients.length).round();
    final totalOrders = clients.fold<int>(0, (a, c) => a + c.orders);
    int bucket(int from, int to) => clients.where((c) => c.orders >= from && c.orders <= to).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        anaStrip(context, [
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
            anaKpi(context, 'kpi-ana-repeat', s['anaRepeatShare'], '$repeat%', Icons.replay_outlined, anaGreen),
        ]),
        const SizedBox(height: ZSpace.md),
        anaPair(
          V31Surface(
            child: V31Card(
              key: const Key('ana-clients-by-orders'),
              title: s['anaClientsByOrders'],
              child: AnaColumns(values: [bucket(1, 1), bucket(2, 2), bucket(3, 4), bucket(5, 1 << 30)], labels: const ['1', '2', '3–4', '5+']),
            ),
          ),
          AnaGroupCard(
            key: const Key('ana-top-clients'),
            title: s['anaTopClients'],
            rows: [
              for (final (i, c) in clients.take(10).indexed) MapEntry('$i', c.orders),
            ],
            label: (i) {
              final name = clients[int.parse(i)].displayName;
              return name?.trim().isNotEmpty == true ? name! : s['clientNoName'];
            },
            emptyText: s['dashNoOrders'],
          ),
          firstFlex: 5,
          secondFlex: 3,
        ),
      ],
    );
  }
}

/// Business tab (slot 091): companies, services coverage, cities and order share.
class AnalyticsBusinessTab extends StatelessWidget {
  const AnalyticsBusinessTab({super.key, required this.sample, required this.orders});
  final AnalyticsSample sample;
  final List<ControlOrder> orders;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final partners = sample.partners;
    final now = DateTime.now();
    final withServices = partners.where((p) => p.servicesCount > 0).length;
    final fresh = partners
        .where((p) => p.createdAt != null && !p.createdAt!.isBefore(now.subtract(const Duration(days: 7))))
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
        anaStrip(context, [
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
            anaKpi(context, 'kpi-ana-new7', s['anaNew7'], '$fresh', Icons.auto_awesome_outlined, anaViolet),
        ]),
        const SizedBox(height: ZSpace.md),
        anaPair(
          AnaGroupCard(
            key: const Key('ana-by-city-partners'),
            title: s['anaByCityPartners'],
            rows: anaTop(byCity, 8),
            label: (slug) => sample.cityNames[slug] ?? slug,
            emptyText: s['dashNoOrders'],
          ),
          AnaGroupCard(
            key: const Key('ana-top-partners-tab'),
            title: s['anaTopPartners'],
            rows: anaTop(byPartner, 8),
            label: (name) => name,
            emptyText: s['dashNoOrders'],
          ),
        ),
      ],
    );
  }
}

/// Specialists tab (slot 092): totals, linkage, verification and company split.
class AnalyticsSpecialistsTab extends StatelessWidget {
  const AnalyticsSpecialistsTab({super.key, required this.sample, required this.orders});
  final AnalyticsSample sample;
  final List<ControlOrder> orders;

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
    final bySpecialist = <String, int>{};
    for (final o in orders) {
      final name = o.specialistName?.trim() ?? '';
      if (name.isNotEmpty) bySpecialist[name] = (bySpecialist[name] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        anaStrip(context, [
            anaKpi(context, 'kpi-ana-spec-total', s['anaSpecTotal'], '${all.length}', Icons.badge_outlined, anaViolet),
            anaKpi(context, 'kpi-ana-spec-linked', s['anaSpecLinked'], '$linked', Icons.link, anaGreen),
            anaKpi(
              context,
              'kpi-ana-spec-verified',
              s['anaSpecVerified'],
              '$verified',
              Icons.fact_check_outlined,
              anaAmber,
            ),
        ]),
        const SizedBox(height: ZSpace.md),
        anaPair(
          AnaGroupCard(
            key: const Key('ana-by-company'),
            title: s['anaByCompany'],
            rows: anaTop(byCompany, 8),
            label: (name) => name,
            emptyText: s['dashNoOrders'],
          ),
          AnaGroupCard(
            key: const Key('ana-top-specialists'),
            title: s['anaTopSpecialists'],
            rows: anaTop(bySpecialist, 8),
            label: (name) => name,
            emptyText: s['dashNoOrders'],
          ),
        ),
      ],
    );
  }
}
