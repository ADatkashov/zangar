import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_presentation.dart' show priceText, statusLabel;
import 'strings.dart';
import 'team_v31.dart';

/// One order of a specialist (BZ-V3-075/080): the start time, the service, the slot with the address or the
/// server price, and the status. No price when the server sent none. The map is on the order screen.
/// [brief] is the BZ-V3-080 row: one line with the day and the price.
class EmployeeOrderCard extends StatelessWidget {
  const EmployeeOrderCard({super.key, required this.order, required this.onTap, this.brief = false});
  final Order order;
  final VoidCallback onTap;
  final bool brief;

  TeamTone get _tone => switch (order.status) {
    OrderStatus.completed => TeamTone.success,
    OrderStatus.cancelled || OrderStatus.declined => TeamTone.neutral,
    OrderStatus.pending => TeamTone.warning,
    _ => TeamTone.info,
  };

  List<Widget> _details(Strings s, ZV31 z, String? price, TextStyle muted) {
    final priceKey = Key('employee-order-price-${order.id}');
    if (brief) {
      final day = DateUtils.isSameDay(order.slot, CityTime.now()) ? s['todayWord'] : formatDay(s.lang, order.slot);
      return [Text(price == null ? day : '$day · $price', key: price == null ? null : priceKey, style: muted)];
    }
    return [
      Text(formatSlotRange(s, order.slot, order.slotMinutes), style: muted),
      Text(order.address, style: muted),
      if (price != null) Text(price, key: priceKey, style: muted),
      if (order.urgent) Text(s['urgentOrder'], style: ZV31Text.captionStrong.copyWith(color: z.dangerFg)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final price = priceText(s, order);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final at = '${order.slot.hour.toString().padLeft(2, '0')}:${order.slot.minute.toString().padLeft(2, '0')}';
    final roomy = MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) >= 340;
    final tag = TeamTag(statusLabel(s, order.status), tone: _tone);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48),
              child: Text(at, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(order.serviceTitle, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  ..._details(s, z, price, muted),
                  if (!roomy) ...[const SizedBox(height: 4), tag],
                ],
              ),
            ),
            if (roomy) ...[const SizedBox(width: 8), ConstrainedBox(constraints: const BoxConstraints(maxWidth: 160), child: tag)],
          ],
        ),
      ),
    );
  }
}
