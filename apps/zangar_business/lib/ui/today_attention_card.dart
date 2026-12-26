import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'strings.dart';
import 'today_card.dart';

/// Ref 14 «Требуют внимания»: one row per order that needs a decision.
class TodayAttentionCard extends StatelessWidget {
  const TodayAttentionCard({super.key, required this.attention, required this.serviceLine, required this.onOpen});

  final List<({Order order, String reason})> attention;
  final String Function(Order) serviceLine;
  final void Function(Order) onOpen;

  @override
  Widget build(BuildContext context) {
    const violet = BizColors.brand;
    final s = Strings.of(context);
    final text = Theme.of(context).textTheme;
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TodayCard(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ZSpace.md,
              ZSpace.sm,
              ZSpace.md,
              ZSpace.sm,
            ),
            child: Text(
              '${s['todayAttention']} (${attention.length})',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          Divider(height: 1, color: colors.outline.withValues(alpha: 0.6)),
          for (var i = 0; i < attention.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 68,
                color: colors.outline.withValues(alpha: 0.6),
              ),
            Builder(
              builder: (context) {
                final order = attention[i].order;
                final pending = order.status == OrderStatus.pending;
                final icon = order.urgent
                    ? Icons.warning_amber_outlined
                    : (pending
                          ? Icons.schedule_outlined
                          : Icons.event_available_outlined);
                final iconColor = order.urgent
                    ? const Color(0xFFD92D20)
                    : (pending ? BizColors.warning : violet);
                final bg = order.urgent
                    ? (dark ? const Color(0xFF3A1D1D) : BizColors.dangerSurface)
                    : (pending
                          ? (dark
                                ? BizColors.warningTintDark
                                : BizColors.warningTint)
                          : (dark
                                ? BizColors.brandSurfaceDark
                                : BizColors.brandSurface));
                return InkWell(
                  key: Key('today-attention-${order.id}'),
                  onTap: () => onOpen(order),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ZSpace.md,
                      vertical: ZSpace.sm,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: bg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: iconColor, size: 28),
                        ),
                        const SizedBox(width: ZSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.orderNumber.isEmpty
                                    ? order.serviceTitle
                                    : order.orderNumber,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                order.orderNumber.isEmpty
                                    ? formatWhen(s.lang, order.slot)
                                    : serviceLine(order),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyMedium?.copyWith(
                                  color: colors.ink,
                                ),
                              ),
                              Text(
                                attention[i].reason,
                                style: text.bodyMedium?.copyWith(
                                  color: pending || order.urgent
                                      ? colors.danger
                                      : colors.muted,
                                  fontWeight: pending || order.urgent
                                      ? FontWeight.w600
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: ZSpace.xs),
                        Icon(Icons.chevron_right, color: colors.muted),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
