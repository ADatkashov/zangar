import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../services/services_api.dart';
import 'order_presentation.dart' show kindOf, statusLabel;
import 'service_category_step.dart' show serviceCategoryIcon;
import 'biz_colors.dart';
import 'strings.dart';

/// Cards below the violet hero of the Business home (reference 11).

/// Service id to its catalog category title, for services that have a known category.
Map<String, String> serviceCategoryTitles(List<OfferService> services, List<ServiceCategory> categories, String lang) {
  final titles = {for (final c in categories) c.id: c.title(lang)};
  return {for (final s in services) if (titles[s.categoryId] != null) s.id: titles[s.categoryId]!};
}

/// White reference card (20dp radius) over the page background; theme-aware surface.
class OverviewCard extends StatelessWidget {
  const OverviewCard({super.key, required this.child, this.padding = const EdgeInsets.all(ZSpace.md)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
    color: ZangarColors.of(context).card,
    elevation: 1,
    shadowColor: Colors.black.withValues(alpha: 0.06),
    borderRadius: BorderRadius.circular(20),
    child: Padding(padding: padding, child: child),
  );
}

/// White quick-action tile of the hero; a two-word label wraps, one word scales down.
class OverviewQuickAction extends StatelessWidget {
  const OverviewQuickAction({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 110),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.xs, vertical: ZSpace.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: BizColors.brand, size: 34),
                  const SizedBox(height: ZSpace.sm),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label.replaceAll(' ', '\n'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: const Color(0xFF1D1B2E), fontWeight: FontWeight.w700, fontSize: 14, height: 1.25),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dismissible growth hint; the close button sits in the top-right corner.
class OverviewPromo extends StatelessWidget {
  const OverviewPromo({super.key, required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('promo-banner'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark ? const [BizColors.brandSurfaceDark, Color(0xFF3B2A72)] : const [Color(0xFFE9E2FE), Color(0xFFE6DCFC)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          Positioned(right: 16, bottom: 6, child: Icon(Icons.trending_up, color: BizColors.brand.withValues(alpha: 0.55), size: 64)),
          Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, 56, ZSpace.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(color: BizColors.brand, shape: BoxShape.circle),
                  child: const Icon(Icons.emoji_events_outlined, color: Color(0xFFFFC24B), size: 24),
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s['promoTitle'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800, color: dark ? Colors.white : BizColors.violetInk)),
                      const SizedBox(height: 2),
                      Text(s['promoBody'], style: t.bodySmall?.copyWith(color: ZangarColors.of(context).ink)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              key: const Key('promo-close'),
              tooltip: s['close'],
              onPressed: onDismiss,
              icon: const Icon(Icons.close, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

/// «Последние заказы»: number, category and service, time and the server status.
class OverviewLatestOrders extends StatelessWidget {
  const OverviewLatestOrders({super.key, required this.orders, required this.categories, required this.header, required this.onOpen});

  final List<Order> orders;

  /// Category title by service id; a missing entry shows the service title alone.
  final Map<String, String> categories;
  final Widget header;
  final ValueChanged<Order> onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return OverviewCard(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.xs),
      child: Column(
        children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: ZSpace.md), child: header),
          if (orders.isEmpty)
            Padding(
              padding: const EdgeInsets.all(ZSpace.md),
              child: Center(child: Text(s['noNewRequests'], style: t.bodyMedium?.copyWith(color: z.muted))),
            )
          else
            Divider(height: 1, color: z.outline.withValues(alpha: 0.6)),
          for (var i = 0; i < orders.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 68, color: z.outline.withValues(alpha: 0.6)),
            _row(context, s, orders[i]),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, Strings s, Order order) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final category = categories[order.serviceId];
    final service = category == null ? order.serviceTitle : '$category · ${order.serviceTitle}';
    final numbered = order.orderNumber.isNotEmpty;
    return InkWell(
      onTap: () => onOpen(order),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: BizColors.brand.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(category == null ? Icons.home_work_outlined : serviceCategoryIcon(category), color: BizColors.brand, size: 22),
            ),
            const SizedBox(width: ZSpace.sm),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    numbered ? '№${order.orderNumber}' : service,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (numbered)
                    Text(service, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: z.ink)),
                  Text(formatDayTime(s, order.slot), maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: z.muted)),
                ],
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status)),
              ),
            ),
            const SizedBox(width: ZSpace.xs),
            Icon(Icons.chevron_right, color: z.muted),
          ],
        ),
      ),
    );
  }
}
