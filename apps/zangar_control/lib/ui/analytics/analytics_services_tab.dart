import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../analytics/analytics_sample.dart';
import '../section_layout.dart';
import '../strings.dart';
import 'analytics_widgets.dart';

/// Services and categories tab (slot 093): active/featured services over the loaded catalog.
class AnalyticsServicesTab extends StatelessWidget {
  const AnalyticsServicesTab({super.key, required this.sample});
  final AnalyticsSample sample;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final services = sample.services;
    final active = services.where((c) => c.active).length;
    final featured = services.where((c) => c.featured).length;
    final catIds = services
        .map((c) => c.categoryId)
        .whereType<String>()
        .toSet();
    final byCategory = <String, int>{};
    final byCity = <String, int>{};
    for (final c in services) {
      if (!c.active) continue;
      final cat = c.categoryId == null
          ? '—'
          : (sample.categoryNames[c.categoryId] ?? c.categoryId!);
      byCategory[cat] = (byCategory[cat] ?? 0) + 1;
      byCity[c.city] = (byCity[c.city] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiStrip(
          children: [
            anaKpi(
              context,
              'kpi-ana-svc-active',
              s['anaActiveServices'],
              '$active',
              Icons.handyman_outlined,
              anaViolet,
            ),
            anaKpi(
              context,
              'kpi-ana-svc-featured',
              s['anaFeatured'],
              '$featured',
              Icons.star_outline,
              anaAmber,
            ),
            anaKpi(
              context,
              'kpi-ana-svc-cats',
              s['anaCategoriesCount'],
              '${catIds.length}',
              Icons.category_outlined,
              anaGreen,
            ),
          ],
        ),
        const SizedBox(height: ZSpace.md),
        AnaGroupCard(
          key: const Key('ana-svc-by-category'),
          title: s['anaByCategories'],
          rows: anaTop(byCategory, 8),
          label: (name) => name,
          total: active,
          emptyText: s['dashNoOrders'],
        ),
        const SizedBox(height: ZSpace.md),
        AnaGroupCard(
          key: const Key('ana-svc-by-city'),
          title: s['anaByCities'],
          rows: anaTop(byCity, 8),
          label: (slug) => sample.cityNames[slug] ?? slug,
          total: active,
          emptyText: s['dashNoOrders'],
        ),
      ],
    );
  }
}
