import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'order_presentation.dart';
import 'order_surface.dart';
import 'strings.dart';

/// Ref 30 compact order card: service, price snapshot and the closing status.
class ClosedOrderSummary extends StatelessWidget {
  const ClosedOrderSummary({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final price = priceText(s, order);
    return OrderSurface(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface, shape: BoxShape.circle),
            child: const Icon(Icons.plumbing_outlined, color: BizColors.brand, size: 26),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Text(
              order.serviceTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (price != null) ...[
                Text(price, key: const Key('order-price'), style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.xs),
              ],
              Container(
                key: const Key('order-status'),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF3A1F2B) : const Color(0xFFFDE2E2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.close, size: 16, color: z.danger),
                    const SizedBox(width: 6),
                    Text(
                      s[order.status == OrderStatus.cancelled ? 'closedPillCancelled' : 'closedPillDeclined'],
                      style: t.bodySmall?.copyWith(color: z.danger, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ref 30 navigation-style row; opens its content in place.
class ClosedOrderRow extends StatelessWidget {
  const ClosedOrderRow({super.key, required this.icon, required this.label, required this.open, required this.onTap});
  final IconData icon;
  final String label;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Semantics(
      button: true,
      expanded: open,
      child: Material(
        color: z.card,
        elevation: 1,
        shadowColor: Colors.black.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                Icon(icon, color: BizColors.brand, size: 24),
                const SizedBox(width: 20),
                Expanded(child: Text(label, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w600))),
                Icon(open ? Icons.expand_more : Icons.chevron_right, color: const Color(0xFF3B1E8F)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
