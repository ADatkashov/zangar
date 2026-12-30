import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../support/support_api.dart';
import 'strings.dart';

import 'support_labels.dart';
import 'v2_list.dart';

/// The list of Control Design V2: chat tile, category, the question, and its order and date under it.
class SupportRequestList extends StatelessWidget {
  const SupportRequestList({super.key, required this.items, required this.onOpen});
  final List<SupportRequest> items;
  final ValueChanged<SupportRequest> onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(color: ZangarColors.of(context).muted);
    return ListView(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.md),
      children: [
        for (final r in items)
          V2Row(
            key: Key('support-${r.id}'),
            onTap: () => onOpen(r),
            leading: const IconTile(icon: Icons.chat_bubble_outline),
            title: categoryLabel(s, r.category),
            subtitle: r.message,
            footer: [Text([if (r.orderNumber.isNotEmpty) r.orderNumber, formatWhen(s.lang, r.createdAt)].join(' · '), style: muted)],
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [ZStatusBadge(kind: supportBadge(s, r).$1, label: supportBadge(s, r).$2), const RowChevron()],
            ),
          ),
        Text('${s['ordersShown']}: ${items.length}', key: const Key('support-shown'), style: muted),
      ],
    );
  }
}
