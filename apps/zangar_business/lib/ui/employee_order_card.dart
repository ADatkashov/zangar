import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_presentation.dart' show kindOf, priceText, statusLabel;
import 'biz_colors.dart';
import 'order_map_actions.dart';
import 'strings.dart';


/// Ref 54 status pill: a check for finished orders, a dot otherwise.
class StatusMarker extends StatelessWidget {
  const StatusMarker({super.key, required this.kind, required this.label});
  final ZStatusKind kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final colors = switch (kind) {
      ZStatusKind.pending || ZStatusKind.declined => z.pending,
      ZStatusKind.confirmed => z.confirmed,
      ZStatusKind.success => z.success,
      ZStatusKind.neutral => z.neutral,
      ZStatusKind.danger => ZStatusColors(fg: z.danger, bg: z.skeleton),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(color: colors.bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(kind == ZStatusKind.success ? Icons.check : Icons.circle, size: kind == ZStatusKind.success ? 14 : 8, color: colors.fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.fg, fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}

/// One order of the employee (ref 54): status over a service tile on the left
/// (orders carry no photo), number and server price on top, then title, address
/// and slot. No price line when the server sent none.
class EmployeeOrderCard extends StatelessWidget {
  const EmployeeOrderCard({super.key, required this.order, required this.onTap});
  final Order order;
  final VoidCallback onTap;

  Widget _left(BuildContext context, Strings s) => SizedBox(
    width: 108,
    child: Column(
      children: [
        StatusMarker(kind: kindOf(order.status), label: statusLabel(s, order.status)),
        const SizedBox(height: ZSpace.sm),
        Container(
          width: 88,
          height: 64,
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.handyman_outlined, color: BizColors.brand, size: 28),
        ),
      ],
    ),
  );

  Widget _numberAndPrice(BuildContext context, Strings s) {
    final theme = Theme.of(context);
    final price = priceText(s, order);
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Text(
            order.orderNumber.isEmpty ? '' : '#${order.orderNumber}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(color: ZangarColors.of(context).muted),
          ),
        ),
        if (price != null)
          Expanded(
            flex: 3,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                price,
                key: Key('employee-order-price-${order.id}'),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ),
      ],
    );
  }

  Widget _fact(BuildContext context, IconData icon, String value) => Padding(
    padding: const EdgeInsets.only(top: ZSpace.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: BizColors.brand),
        const SizedBox(width: ZSpace.xs),
        Expanded(
          child: Text(value, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: ZangarColors.of(context).muted)),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return ZCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
        children: [
          _left(context, s),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _numberAndPrice(context, s),
                Text(
                  order.serviceTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                _fact(context, Icons.location_on_outlined, order.address),
                _fact(context, Icons.calendar_today_outlined, formatSlotRange(s, order.slot, order.slotMinutes)),
                if (order.urgent)
                  Text(s['urgentOrder'], style: theme.textTheme.bodySmall?.copyWith(color: colors.danger, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: colors.muted),
        ],
          ),
          if (order.isOpen) OrderMapActions(order: order),
        ],
      ),
    );
  }
}
