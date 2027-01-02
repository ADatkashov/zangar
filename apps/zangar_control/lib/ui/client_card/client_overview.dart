import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../clients/client_directory_api.dart';
import '../localization/admin_strings.dart';
import '../order_presentation.dart' show orderStatusLabel;
import '../people_v31.dart';
import '../strings.dart';

/// 010: counters, orders by status, block details, and the honest privacy note.
class ClientOverviewTab extends StatelessWidget {
  const ClientOverviewTab({super.key, required this.overview});
  final ClientOverview overview;

  String _day(AdminStrings a, DateTime? t) => shortDate(a.lang, t);

  @override
  Widget build(BuildContext context) {
    final a = AdminStrings.of(context);
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final o = overview;
    final block = o.block;
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return ListView(
      key: const Key('client-overview'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        PKpiRow(
          tiles: [
            PKpi(
              key: const Key('cd-orders'),
              label: a['cdOrders'],
              value: '${o.orders}',
              hint: '${a['cdFirstOrder']}: ${_day(a, o.firstOrderAt)}\n${a['cdLastOrder']}: ${_day(a, o.lastOrderAt)}',
            ),
            PKpi(
              key: const Key('cd-reviews'),
              label: a['cdReviews'],
              value: '${o.reviews}',
              hint: '${o.publishedReviews} ${a['cdPublished']}'
                  '${o.averageRating == null ? '' : '\n${a['cdAvgRating']}: ${o.averageRating!.toStringAsFixed(1)}'}',
            ),
            PKpi(
              key: const Key('cd-disputes'),
              label: a['cdDisputes'],
              value: '${o.disputes}',
              hint: '${o.openDisputes} ${a['cdOpen']}',
            ),
          ],
        ),
        if (o.ordersByStatus.isNotEmpty) ...[
          const SizedBox(height: 16),
          PCard(
            key: const Key('cd-by-status'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(a['cdByStatus'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
                const SizedBox(height: 4),
                for (final e in o.ordersByStatus.entries) PLine(orderStatusLabel(s, e.key), '${e.value}'),
              ],
            ),
          ),
        ],
        if (block != null) ...[const SizedBox(height: 16), ClientBlockCard(block: block)],
        const SizedBox(height: 16),
        Text(a['cdPrivacy'], key: const Key('cd-privacy'), style: muted),
      ],
    );
  }
}

/// Why, when and by whom a client is blocked.
class ClientBlockCard extends StatelessWidget {
  const ClientBlockCard({super.key, required this.block});
  final ClientBlock block;

  @override
  Widget build(BuildContext context) {
    final a = AdminStrings.of(context);
    final z = ZV31.of(context);
    return PCard(
      key: const Key('cd-block-info'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PTag(tone: PTone.danger, label: a['cdBlockedBadge']),
          const SizedBox(height: 8),
          Text('${a['cdReason']}: ${block.reason}', style: ZV31Text.body.copyWith(color: z.ink)),
          Text(
            '${a['cdBlockedAt']}: ${formatWhen(a.lang, block.blockedAt.toLocal())} · ${a['cdBlockedBy']}: ${block.blockedBy}',
            style: ZV31Text.caption.copyWith(color: z.inkMuted),
          ),
        ],
      ),
    );
  }
}
