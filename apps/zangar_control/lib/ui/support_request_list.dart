import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../support/support_api.dart';
import 'strings.dart';

import 'support_labels.dart';
import 'control_palette.dart';

IconData _categoryIcon(String c) => switch (c) {
  'payment' => Icons.payment_outlined,
  'order' => Icons.receipt_long_outlined,
  'app' => Icons.phone_android_outlined,
  _ => Icons.category_outlined,
};

class SupportRequestList extends StatelessWidget {
  const SupportRequestList({super.key, required this.items, required this.onOpen});
  final List<SupportRequest> items;
  final ValueChanged<SupportRequest> onOpen;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 900 && MediaQuery.textScalerOf(context).scale(16) <= 20;
        return wide ? _table(context, s) : _cards(context, s);
      },
    );
  }

  Widget _cards(BuildContext context, Strings s) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView.separated(
      padding: const EdgeInsets.all(ZSpace.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: ZSpace.md),
      itemBuilder: (context, i) {
        final r = items[i];
        final (kind, label) = supportBadge(s, r);
        return ZCard(
          key: Key('support-${r.id}'),
          onTap: () => onOpen(r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: ZSpace.sm,
                runSpacing: ZSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(categoryLabel(s, r.category), style: t.titleMedium),
                  ZStatusBadge(kind: kind, label: label),
                ],
              ),
              const SizedBox(height: ZSpace.xs),
              Text(r.message, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: ZSpace.xs),
              Text(
                [if (r.orderNumber.isNotEmpty) r.orderNumber, formatWhen(s.lang, r.createdAt)].join(' · '),
                style: TextStyle(color: z.muted),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _table(BuildContext context, Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget head(String text, int flex) => Expanded(
      flex: flex,
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(color: colors.muted, fontWeight: FontWeight.w600),
      ),
    );
    Widget cell(String text, int flex, {FontWeight? weight, Color? color}) => Expanded(
      flex: flex,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight, color: color),
      ),
    );
    return ListView(
      key: const Key('support-table'),
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.sm),
          child: Row(
            children: [
              head(s['supThNumber'], 14),
              head(s['supThTopic'], 34),
              head(s['supThCategory'], 18),
              head(s['supThOrder'], 16),
              head(s['supThStatus'], 18),
              head(s['supThCreated'], 18),
              head(s['supThLastReply'], 18),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final r in items)
          InkWell(
            key: Key('support-${r.id}'),
            onTap: () => onOpen(r),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: 10),
              child: Row(
                children: [
                  cell(r.id.length > 8 ? r.id.substring(0, 8) : r.id, 14, color: colors.primary, weight: FontWeight.w600),
                  cell(r.message, 34),
                  Expanded(
                    flex: 18,
                    child: Row(
                      children: [
                        Icon(_categoryIcon(r.category), size: 16, color: controlViolet),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            categoryLabel(s, r.category),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  cell(r.orderNumber.isEmpty ? '—' : r.orderNumber, 16),
                  Expanded(
                    flex: 18,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(kind: supportBadge(s, r).$1, label: supportBadge(s, r).$2),
                    ),
                  ),
                  cell(formatWhen(s.lang, r.createdAt), 18),
                  cell(r.repliedAt == null ? '—' : formatWhen(s.lang, r.repliedAt!), 18),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.sm),
          child: Text('${s['ordersShown']}: ${items.length}', key: const Key('support-shown'), style: theme.textTheme.bodySmall),
        ),
      ],
    );
  }
}
