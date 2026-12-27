import 'package:material_ui/material_ui.dart';
import 'package:zangar_calendar/zangar_calendar.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/models.dart';
import '../checkout/checkout_common.dart' show networkImage;
import '../ui/strings.dart';
import 'orders_models.dart';
import 'orders_widgets.dart';

/// Compact header card (ref 11): service photo, title, category, order number and the status
/// pill. Slot/address/price live on the orders list and in the contact sheet.
class OrderServiceCard extends StatelessWidget {
  const OrderServiceCard({super.key, required this.order});
  final OrderCardData order;
  @override
  Widget build(BuildContext context) {
    final o = order;
    return Column(children: [
      _summary(context),
      if (const {BookingStatus.confirmed, BookingStatus.assigned, BookingStatus.accepted}.contains(o.status))
        BookingCalendarButton(title: o.serviceTitle, start: o.slot, end: o.slotEnd),
    ]);
  }

  Widget _summary(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final o = order;
    final img = networkImage(o.imageUrl, cacheKey: 'order-${o.id}-${o.serviceId}');
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Container(
        key: const Key('history-service-card'),
        padding: EdgeInsets.all(u(26)),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(40)), border: Border.all(color: c.cardBorder)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(borderRadius: BorderRadius.circular(u(24)), child: SizedBox(width: u(150), height: u(130), child: ColoredBox(color: c.tile, child: img ?? Icon(Icons.home_repair_service_outlined, color: c.icon, size: u(52))))),
          SizedBox(width: u(20)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Text(o.serviceTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(29), weight: FontWeight.w800, color: c.ink, height: 1.2))), SizedBox(width: u(8)), Flexible(child: OrderStatusBadge(status: o.status))]),
              if (o.category != null) Text(o.category!, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(26), color: c.accent)),
              SizedBox(height: u(6)),
              Text(s['orNumberShort'].replaceAll('{n}', o.orderNumber), key: const Key('history-number'), maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(26), weight: FontWeight.w600, color: c.ink)),
            ]),
          ),
        ]),
      ),
    );
  }
}
