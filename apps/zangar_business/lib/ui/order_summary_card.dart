import 'package:kunde_maps_sdk/kunde_maps_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'biz_colors.dart';
import 'order_presentation.dart';
import 'order_map_actions.dart';
import 'strings.dart';
import 'order_surface.dart';

/// Builds the order-location map. Injectable so widget tests substitute a harmless
/// container for the platform map view (the Client `AddressMapBuilder` pattern, ADR-010).
typedef OrderMapBuilder = Widget Function(BuildContext context, double latitude, double longitude);

class OrderSummaryCard extends StatelessWidget {
  const OrderSummaryCard({
    super.key,
    required this.order,
    required this.mapKey,
    required this.busy,
    required this.onCall,
    required this.callMessage,
    required this.orderMapBuilder,
    this.showHeading = true,
    this.compact = false,
  });

  /// False where the service, price and status are already shown above (ref 30).
  final bool showHeading;

  /// Ref 24 (execution): short date and address lines.
  final bool compact;
  final Order order;
  final GlobalKey mapKey;
  final bool busy;
  final VoidCallback onCall;
  final String? callMessage;
  final OrderMapBuilder? orderMapBuilder;

  String _dateTimeLabel(Strings s) => formatSlotRange(s, order.slot, order.slotMinutes);

  Widget _divider(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
    child: Divider(height: 1, color: ZangarColors.of(context).outline.withValues(alpha: 0.5)),
  );

  Widget _factRow(BuildContext context, Strings s, IconData icon, String label, String value, {Key? valueKey, Widget? trailing}) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: BizColors.brand, size: 22),
        const SizedBox(width: ZSpace.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: t.bodySmall?.copyWith(color: z.muted)),
              Text(
                value,
                key: valueKey,
                style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: ZSpace.sm), trailing],
      ],
    );
  }

  Widget _compactFact(BuildContext context, IconData icon, String value, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(icon, size: 20, color: BizColors.brand),
        const SizedBox(width: ZSpace.sm),
        Expanded(child: Text(value, style: Theme.of(context).textTheme.bodyMedium)),
        ?trailing,
      ],
    ),
  );

  Widget? _mapButton(BuildContext context, Strings s) {
    if (order.latitude == null || order.longitude == null) return null;
    return IconButton(
      key: const Key('order-map-open'),
      tooltip: s['mapTitle'],
      onPressed: () {
        final ctx = mapKey.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.2);
      },
      icon: const Icon(Icons.map_outlined, color: BizColors.brand),
      style: IconButton.styleFrom(
        backgroundColor: Theme.of(context).brightness == Brightness.dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return OrderSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeading) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark ? BizColors.brandSurfaceDark : BizColors.brandSurface,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.plumbing_outlined, color: BizColors.brand, size: 26),
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.serviceTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (order.urgent || order.materialsNeeded) ...[
                        const SizedBox(height: ZSpace.xs),
                        Wrap(
                          spacing: ZSpace.xs,
                          runSpacing: ZSpace.xs,
                          children: [
                            if (order.urgent) ZStatusBadge(kind: ZStatusKind.danger, label: s['urgentOrder']),
                            if (order.materialsNeeded) ZStatusBadge(kind: ZStatusKind.neutral, label: s['materialsNeeded']),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: ZSpace.sm),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (priceText(s, order) != null)
                        Text(
                          priceText(s, order)!,
                          key: const Key('order-price'),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      const SizedBox(height: ZSpace.xs),
                      ZStatusBadge(key: const Key('order-status'), kind: kindOf(order.status), label: statusLabel(s, order.status)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: ZSpace.md),
            Divider(height: 1, color: z.outline.withValues(alpha: 0.6)),
            const SizedBox(height: ZSpace.sm),
          ],
          // Ref 24 (execution): date and address as two plain lines, without labels and dividers.
          if (compact) ...[
            _compactFact(context, Icons.calendar_month_outlined, _dateTimeLabel(s)),
            _compactFact(context, Icons.location_on_outlined, orderAddress(s, order), trailing: _mapButton(context, s)),
          ] else
            _factRow(context, s, Icons.location_on_outlined, s['address'], orderAddress(s, order), trailing: _mapButton(context, s)),
          if (order.latitude != null && order.longitude != null) ...[
            const SizedBox(height: ZSpace.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(ZSpace.radius),
              child: KeyedSubtree(
                key: mapKey,
                child: SizedBox(
                  key: const Key('order-map'),
                  height: 200,
                  child: (orderMapBuilder ?? _kundeOrderMap)(context, order.latitude!, order.longitude!),
                ),
              ),
            ),
          ],
          OrderMapActions(order: order),
          if (!compact) ...[_divider(context)],
          if (!compact) _factRow(context, s, Icons.calendar_month_outlined, s['dateTimeLabel'], _dateTimeLabel(s)),
          if (order.customerName != null) ...[
            _divider(context),
            _factRow(
              context,
              s,
              Icons.person_outline,
              s['customer'],
              order.customerName!,
              valueKey: const Key('order-customer'),
              trailing: IconButton(
                key: const Key('order-call-customer'),
                tooltip: s['callCustomer'],
                onPressed: busy ? null : onCall,
                icon: const Icon(Icons.call_outlined, color: BizColors.brand),
                style: IconButton.styleFrom(
                  backgroundColor: Theme.of(context).brightness == Brightness.dark
                      ? BizColors.brandSurfaceDark
                      : BizColors.brandSurface,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            if (callMessage != null) ...[
              const SizedBox(height: ZSpace.xs),
              Text(
                callMessage!,
                key: const Key('order-call-message'),
                style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ],
          if (order.canDecide && order.decisionDeadline != null) ...[
            const SizedBox(height: ZSpace.sm),
            DecisionDeadlineLabel(key: const Key('order-decision-deadline'), deadline: order.decisionDeadline!),
          ],
        ],
      ),
    );
  }
}

/// The real map: the owner's KUNDE Maps SDK over the self-hosted PMTiles stack
/// (ADR-010). `fromEnvironment` supplies the DEV platform URLs by default; builds
/// for other environments pass the same dart-defines the KUNDE app uses. No API
/// key belongs in a mobile build.
Widget _kundeOrderMap(BuildContext context, double latitude, double longitude) {
  final point = GeoPoint(latitude, longitude);
  final dark = Theme.of(context).brightness == Brightness.dark;
  return KundeMapView(
    config: MapsConfig.fromEnvironment(language: Strings.of(context).lang),
    initialCenter: point,
    initialZoom: 15,
    dark: dark,
    onReady: (controller) => controller.markers.setAll([MapMarker(id: 'order', point: point, color: MapMarker.destination)]),
  );
}
