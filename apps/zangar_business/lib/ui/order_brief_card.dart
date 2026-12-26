import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';

/// Peach status pill of the order-flow references (22, 23, 25, 26).
class OrderPill extends StatelessWidget {
  const OrderPill(this.text, {super.key, this.background, this.foreground = BizColors.warningText, this.icon});
  final String text;
  final Color? background;
  final Color foreground;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background ?? (dark ? BizColors.warningSurfaceDark : BizColors.warningSurface),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: foreground), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: foreground, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// One fact line under the card's divider: violet icon, optional muted label, value.
class OrderBriefFact {
  const OrderBriefFact(this.icon, this.value, {this.label, this.valueKey});
  final IconData icon;
  final String value;
  final String? label;
  final Key? valueKey;
}

/// The compact order card shared by the order-flow screens (refs 22-27): service
/// icon and title on the left, price and status pill against the right edge.
class OrderBriefCard extends StatelessWidget {
  const OrderBriefCard({
    super.key,
    required this.title,
    required this.status,
    this.price,
    this.facts = const [],
    this.titleKey,
    this.priceKey,
    this.footer,
  });

  final String title;
  final String? price;
  final Widget status;
  final List<OrderBriefFact> facts;
  final Key? titleKey;
  final Key? priceKey;

  /// Optional actions under the facts.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    return ZCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, bounds) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface, shape: BoxShape.circle),
                  child: const Icon(Icons.plumbing_outlined, color: BizColors.brand, size: 30),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Text(
                    title,
                    key: titleKey,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: ZSpace.sm),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: bounds.maxWidth * .45),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (price != null)
                        Text(
                          price!,
                          key: priceKey,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      const SizedBox(height: ZSpace.xs),
                      status,
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (facts.isNotEmpty) ...[
            const SizedBox(height: ZSpace.md),
            Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
            const SizedBox(height: ZSpace.xs),
          ],
          for (final fact in facts)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.xs),
              child: Row(
                crossAxisAlignment: fact.label == null ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                children: [
                  Icon(fact.icon, color: BizColors.brand, size: 22),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (fact.label != null) Text(fact.label!, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                        Text(fact.value, key: fact.valueKey, style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ?footer,
        ],
      ),
    );
  }
}
