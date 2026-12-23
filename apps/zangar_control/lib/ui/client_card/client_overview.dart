import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../clients/client_directory_api.dart';
import '../localization/admin_strings.dart';
import '../order_presentation.dart' show orderStatusLabel;
import '../strings.dart';

/// 010: counters, orders by status, block details, and the honest privacy note.
class ClientOverviewTab extends StatelessWidget {
  const ClientOverviewTab({super.key, required this.overview});
  final ClientOverview overview;

  Widget _tile(BuildContext context, String key, String label, String value, [String? hint]) {
    final t = Theme.of(context).textTheme;
    final muted = ZangarColors.of(context).muted;
    return SizedBox(
      width: 240,
      child: ZCard(
        key: Key(key),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: t.bodySmall?.copyWith(color: muted)),
            Text(value, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            if (hint != null) Text(hint, style: t.bodySmall?.copyWith(color: muted)),
          ],
        ),
        ),
      ),
    );
  }

  String _day(AdminStrings a, DateTime? t) => t == null ? '—' : formatWhen(a.lang, t.toLocal());

  @override
  Widget build(BuildContext context) {
    final a = AdminStrings.of(context);
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final o = overview;
    final block = o.block;
    return ListView(
      key: const Key('client-overview'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Wrap(
          spacing: ZSpace.sm,
          runSpacing: ZSpace.sm,
          children: [
            _tile(context, 'cd-orders', a['cdOrders'], '${o.orders}', '${a['cdFirstOrder']}: ${_day(a, o.firstOrderAt)}\n${a['cdLastOrder']}: ${_day(a, o.lastOrderAt)}'),
            _tile(
              context,
              'cd-reviews',
              a['cdReviews'],
              '${o.reviews}',
              '${o.publishedReviews} ${a['cdPublished']}'
                  '${o.averageRating == null ? '' : '\n${a['cdAvgRating']}: ${o.averageRating!.toStringAsFixed(1)}'}',
            ),
            _tile(context, 'cd-disputes', a['cdDisputes'], '${o.disputes}', '${o.openDisputes} ${a['cdOpen']}'),
          ],
        ),
        if (o.ordersByStatus.isNotEmpty) ...[
          const SizedBox(height: ZSpace.md),
          ZCard(
            key: const Key('cd-by-status'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a['cdByStatus'], style: t.titleMedium),
                const SizedBox(height: ZSpace.sm),
                for (final e in o.ordersByStatus.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(child: Text(orderStatusLabel(s, e.key))),
                        Text('${e.value}', style: t.titleSmall),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (block != null) ...[
          const SizedBox(height: ZSpace.md),
          ZCard(
            key: const Key('cd-block-info'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ZStatusBadge(kind: ZStatusKind.danger, label: a['cdBlockedBadge']),
                const SizedBox(height: ZSpace.sm),
                Text('${a['cdReason']}: ${block.reason}'),
                Text(
                  '${a['cdBlockedAt']}: ${formatWhen(a.lang, block.blockedAt.toLocal())} · ${a['cdBlockedBy']}: ${block.blockedBy}',
                  style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: ZSpace.md),
        Text(
          a['cdPrivacy'],
          key: const Key('cd-privacy'),
          style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
        ),
      ],
    );
  }
}
