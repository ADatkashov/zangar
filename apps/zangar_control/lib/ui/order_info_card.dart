import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../orders/orders_api.dart';
import '../orders/orders_page_api.dart';
import 'localization/wire_strings.dart';
import 'order_presentation.dart';
import 'strings.dart';

/// Icon, label and value on one line; the label column is fixed on wide cards so values align (ref-001/016).
class OrderFactRow extends StatelessWidget {
  const OrderFactRow(this.icon, this.label, this.value, {super.key, this.child});

  final IconData icon;
  final String label;
  final String value;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final text = child ?? Text(value, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600));
    final name = Text(label, style: t.bodyMedium?.copyWith(color: z.muted));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: LayoutBuilder(
        builder: (context, c) {
          final stacked = c.maxWidth < 320 || MediaQuery.textScalerOf(context).scale(16) > 22;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: z.muted),
              const SizedBox(width: ZSpace.sm),
              if (stacked)
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [name, text]))
              else ...[
                SizedBox(width: c.maxWidth * 0.38, child: name),
                Expanded(child: text),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// The order card that heads the estimate and payment tabs (ref-001): number and status, client, service, address,
/// visit time and specialist. A missing value is shown as absent.
class OrderInfoCard extends StatelessWidget {
  const OrderInfoCard({super.key, required this.order, this.extras});

  final ControlOrder order;
  final OrderExtras? extras;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final t = Theme.of(context).textTheme;
    final o = order;
    return ZCard(
      key: const Key('order-info'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: ZSpace.sm,
            runSpacing: ZSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(o.orderNumber.isEmpty ? o.serviceTitle : '${s['orderDetails']} ${o.orderNumber}', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              ZStatusBadge(kind: orderStatusKind(o.status), label: orderStatusLabel(s, o.status)),
            ],
          ),
          const SizedBox(height: ZSpace.xs),
          OrderFactRow(Icons.person_outline, w['ordThClient'], extras?.clientName ?? '—'),
          OrderFactRow(Icons.build_outlined, s['ordersThService'], o.serviceTitle),
          OrderFactRow(Icons.location_on_outlined, s['ordersThAddress'], o.address),
          OrderFactRow(Icons.calendar_month_outlined, s['odWhen'], orderVisitTime(s, o)),
          OrderFactRow(Icons.engineering_outlined, s['ordersThSpecialist'], o.specialistName ?? s['noSpecialist']),
          if (o.address.isNotEmpty || o.hasMapPoint) ...[
            const SizedBox(height: ZSpace.sm),
            MapActionButtons(latitude: o.latitude, longitude: o.longitude, address: o.address),
          ],
        ],
      ),
    );
  }
}
