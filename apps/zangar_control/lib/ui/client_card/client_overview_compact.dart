import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../clients/client_directory_api.dart';
import '../localization/admin_strings.dart';
import '../order_presentation.dart' show orderStatusLabel;
import '../people_v31.dart';
import '../settings/v31_parts.dart' show V31IconTile;
import '../strings.dart';
import 'client_tabs.dart' show clientOrderPrice;

/// 127:252051, the phone overview: counters as rows, the last orders, then the privacy note and [action].
class ClientOverviewCompact extends StatefulWidget {
  const ClientOverviewCompact({super.key, required this.api, required this.overview, required this.onOrders, required this.block, required this.action});
  final ClientDirectoryApi api;
  final ClientOverview overview;

  /// Opens the orders tab.
  final VoidCallback onOrders;

  /// Block details of a blocked client.
  final Widget? block;
  final Widget? action;

  @override
  State<ClientOverviewCompact> createState() => _ClientOverviewCompactState();
}

class _ClientOverviewCompactState extends State<ClientOverviewCompact> {
  List<ClientOrder> _recent = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// The counters stand on their own: when the list cannot be read the block of last orders is left out.
  Future<void> _load() async {
    try {
      final page = await widget.api.orders(widget.overview.subject);
      if (mounted) setState(() => _recent = page.items.take(2).toList());
    } on Object {
      if (mounted) setState(() => _recent = const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = AdminStrings.of(context);
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final o = widget.overview;
    final rating = o.averageRating;
    return ListView(
      key: const Key('client-overview'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        PLine(a['cdOrders'], '${o.orders}', key: const Key('cd-orders')),
        PLine(a['cdAvgRating'], rating == null ? '—' : rating.toStringAsFixed(1).replaceAll('.', a.lang == 'en' ? '.' : ',')),
        PLine(a['cdReviewsPublished'], '${o.publishedReviews}', key: const Key('cd-reviews')),
        PLine(a['cdDisputes'], '${o.disputes} · ${a['cdOpenCount']} ${o.openDisputes}', key: const Key('cd-disputes')),
        if (_recent.isNotEmpty) ...[
          const SizedBox(height: ZSpace.sm),
          Text(a['cdRecent'], style: ZV31Text.subtitle.copyWith(color: z.ink)),
          for (final order in _recent)
            ListTile(
              key: Key('cd-recent-${order.id}'),
              contentPadding: EdgeInsets.zero,
              leading: const V31IconTile(Icons.assignment_outlined),
              title: Text('№${order.orderNumber} · ${order.serviceTitle}', style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
              subtitle: Text('${orderStatusLabel(s, order.status)} · ${clientOrderPrice(s, order)}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              trailing: Icon(Icons.chevron_right, color: z.inkMuted),
              onTap: widget.onOrders,
            ),
        ],
        if (widget.block != null) ...[const SizedBox(height: ZSpace.sm), widget.block!],
        const SizedBox(height: ZSpace.sm),
        Text(
          a['cdPrivacy'],
          key: const Key('cd-privacy'),
          style: ZV31Text.caption.copyWith(color: z.inkMuted),
        ),
        if (widget.action != null) ...[const SizedBox(height: ZSpace.sm), widget.action!],
      ],
    );
  }
}
