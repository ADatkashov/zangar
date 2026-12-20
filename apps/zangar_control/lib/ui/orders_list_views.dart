import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'order_parts.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// Active-orders map (slot 047, ref-063 composition): the same fetched list on the
/// KUNDE map — only orders carrying a customer point get a marker. Routes/ETA and
/// the client column are not faked (no such control data).
class OrdersMapView extends StatelessWidget {
  const OrdersMapView({super.key, required this.orders, required this.onOpen});

  final List<ControlOrder> orders;
  final void Function(ControlOrder order) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final items = orders;
    final points = [
      for (final o in items)
        if (o.hasMapPoint) o,
    ];
    if (points.isEmpty) {
      return ZEmptyState(
        key: const Key('ord-map-empty'),
        title: s['ordMapNoPoints'],
      );
    }
    final center = GeoPoint(
      points.fold<double>(0, (sum, o) => sum + o.latitude!) / points.length,
      points.fold<double>(0, (sum, o) => sum + o.longitude!) / points.length,
    );
    return ListView(
      key: const Key('ord-map-scroll'),
      padding: const EdgeInsets.fromLTRB(
        ZSpace.md,
        ZSpace.xs,
        ZSpace.md,
        ZSpace.xl,
      ),
      children: [
        Text(
          '${s['ordMapTitle']} (${points.length})',
          key: const Key('ord-map-title'),
          style: t.titleMedium,
        ),
        const SizedBox(height: ZSpace.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 360,
            child: KundeMapView(
              key: const Key('ord-map-view'),
              config: MapsConfig.fromEnvironment(language: s.lang),
              initialCenter: center,
              initialZoom: 12,
              dark: Theme.of(context).brightness == Brightness.dark,
              onReady: (controller) => controller.markers.setAll([
                for (final o in points)
                  MapMarker(
                    id: o.id,
                    point: GeoPoint(o.latitude!, o.longitude!),
                    color: MapMarker.destination,
                  ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: ZSpace.md),
        for (final o in points)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ZCard(
              key: Key('ord-map-item-${o.id}'),
              onTap: () => onOpen(o),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          o.orderNumber.isNotEmpty
                              ? '${o.orderNumber} · ${o.serviceTitle}'
                              : o.serviceTitle,
                          style: t.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          o.address,
                          style: t.bodySmall?.copyWith(
                            color: ZangarColors.of(context).muted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Flexible(
                    child: ZStatusBadge(
                      kind: orderStatusKind(o.status),
                      label: orderStatusLabel(s, o.status),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Narrow layout: one card per order.
class OrdersCardList extends StatelessWidget {
  const OrdersCardList({super.key, required this.orders, required this.onOpen});

  final List<ControlOrder> orders;
  final void Function(ControlOrder order) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final items = orders;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return ListView(
      key: const Key('orders-list'),
      padding: const EdgeInsets.fromLTRB(
        ZSpace.md,
        ZSpace.xs,
        ZSpace.md,
        ZSpace.xl,
      ),
      children: [
        for (final o in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ZCard(
              key: Key('order-${o.id}'),
              onTap: () => onOpen(o),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: ZSpace.sm,
                    runSpacing: ZSpace.xs,
                    children: [
                      Text(o.serviceTitle, style: t.titleMedium),
                      ZStatusBadge(
                        kind: orderStatusKind(o.status),
                        label: orderStatusLabel(s, o.status),
                      ),
                    ],
                  ),
                  const SizedBox(height: ZSpace.xs),
                  Text(
                    '${o.orderNumber.isEmpty ? o.partnerName : '${o.orderNumber} · ${o.partnerName}'} · ${orderTimestamp(s, o.slot)}',
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                  Text(
                    o.address,
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.sm),
          child: Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('orders-shown'),
            style: t.bodySmall,
          ),
        ),
      ],
    );
  }
}

/// Wide layout (from 960 px): a dense table with one row per order.
class OrdersTable extends StatelessWidget {
  const OrdersTable({super.key, required this.orders, required this.onOpen});

  final List<ControlOrder> orders;
  final void Function(ControlOrder order) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final items = orders;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    Widget cell(
      String text,
      int flex, {
      TextAlign align = TextAlign.start,
      FontWeight? weight,
    }) => Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: align,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: t.bodyMedium?.copyWith(fontWeight: weight),
      ),
    );
    Widget head(String text, int flex, {TextAlign align = TextAlign.start}) =>
        Expanded(
          flex: flex,
          child: Text(
            text,
            textAlign: align,
            style: t.bodySmall?.copyWith(
              color: z.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
    return ListView(
      key: const Key('orders-list'),
      padding: const EdgeInsets.fromLTRB(
        ZSpace.md,
        ZSpace.xs,
        ZSpace.md,
        ZSpace.xl,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ZSpace.sm,
            vertical: ZSpace.sm,
          ),
          child: Row(
            children: [
              head(s['ordersThNumber'], 14),
              head(s['ordersThService'], 26),
              head(s['ordersThCompany'], 20),
              head(s['ordersThAddress'], 30),
              head(s['ordersThSpecialist'], 22),
              head(s['ordersThStatus'], 20),
              head(s['ordersThTime'], 20),
              head(s['ordersThSum'], 14, align: TextAlign.right),
            ],
          ),
        ),
        const Divider(height: 1),
        for (final o in items)
          InkWell(
            key: Key('order-${o.id}'),
            onTap: () => onOpen(o),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.sm,
                vertical: 10,
              ),
              child: Row(
                children: [
                  cell(
                    o.orderNumber.isEmpty ? '—' : o.orderNumber,
                    14,
                    weight: FontWeight.w600,
                  ),
                  Expanded(
                    flex: 26,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.build_outlined,
                          size: 17,
                          color: Color(0xFF7939E4),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            o.serviceTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  cell(o.partnerName, 20),
                  Expanded(
                    flex: 30,
                    child: Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: z.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            o.address,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 22,
                    child: Row(
                      children: [
                        OrderInitialAvatar(
                          name: o.specialistName,
                          radius: 13,
                          fontSize: 11,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            o.specialistName ?? '—',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 20,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ZStatusBadge(
                        kind: orderStatusKind(o.status),
                        label: orderStatusLabel(s, o.status),
                      ),
                    ),
                  ),
                  cell(_timeRange(s, o), 20),
                  cell(
                    orderPrice(s, o),
                    14,
                    align: TextAlign.right,
                    weight: FontWeight.w600,
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.only(top: ZSpace.sm),
          child: Text(
            '${s['ordersShown']}: ${items.length}',
            key: const Key('orders-shown'),
            style: t.bodySmall,
          ),
        ),
      ],
    );
  }
}

String _timeRange(Strings s, ControlOrder o) {
  String p(int n) => n.toString().padLeft(2, '0');
  final mins = o.slotMinutes;
  if (mins == null || mins <= 0) return orderTimestamp(s, o.slot);
  final end = o.slot.add(Duration(minutes: mins));
  return '${p(o.slot.day)}.${p(o.slot.month)} ${p(o.slot.hour)}:${p(o.slot.minute)} – ${p(end.hour)}:${p(end.minute)}';
}
