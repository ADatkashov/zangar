import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_api.dart';
import 'control_order_map.dart';
import 'order_parts.dart';
import 'order_presentation.dart';
import 'order_stepper.dart';
import 'strings.dart';

/// Overview tab: address and map, service, assigned specialist, the status stepper and the key facts.
class OrderOverviewTab extends StatelessWidget {
  const OrderOverviewTab({
    super.key,
    required this.order,
    required this.events,
  });

  final ControlOrder order;
  final List<AuditEvent>? events;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final o = order;
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final addressCard = ZCard(
      key: const Key('detail-address'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OrderSectionTitle(Icons.location_on_outlined, s['odAddress']),
          const SizedBox(height: ZSpace.sm),
          Text(o.address, style: t.bodyLarge),
          if (o.hasMapPoint) ...[
            const SizedBox(height: ZSpace.md),
            ControlOrderMap(order: o),
          ],
        ],
      ),
    );
    final serviceCard = ZCard(
      key: const Key('detail-service'),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: orderAccent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.build_outlined,
              color: Color(0xFF7939E4),
              size: 26,
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  o.serviceTitle,
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  o.partnerName,
                  style: t.bodySmall?.copyWith(color: z.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            orderPrice(s, o),
            style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
    final specialistCard = ZCard(
      key: const Key('detail-specialist-mini'),
      child: Row(
        children: [
          OrderInitialAvatar(name: o.specialistName, radius: 21, fontSize: 16),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['odAssignedSpec'],
                  style: t.bodySmall?.copyWith(color: z.muted),
                ),
                Text(
                  o.specialistName ?? s['noSpecialist'],
                  style: t.titleSmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final stepperCard = ZCard(
      key: const Key('detail-stepper'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OrderSectionTitle(Icons.timeline, s['odTabStatuses']),
          const SizedBox(height: ZSpace.md),
          OrderStepper(order: o, events: events ?? const <AuditEvent>[]),
        ],
      ),
    );
    final factsCard = ZCard(
      key: const Key('detail-facts'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Fact(
            Icons.calendar_month_outlined,
            s['odWhen'],
            orderVisitTime(s, o),
          ),
          _Fact(
            Icons.schedule_outlined,
            s['odDuration'],
            orderDuration(s, o.slotMinutes),
          ),
          _Fact(Icons.payments_outlined, s['odCost'], orderPrice(s, o)),
          _Fact(Icons.business_outlined, s['odCompany'], o.partnerName),
          Padding(
            padding: const EdgeInsets.only(top: ZSpace.sm),
            child: Row(
              children: [
                const Icon(
                  Icons.flag_outlined,
                  size: 19,
                  color: Color(0xFF7939E4),
                ),
                const SizedBox(width: ZSpace.sm),
                Expanded(
                  child: Text(
                    s['odTabStatuses'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyMedium?.copyWith(color: z.muted),
                  ),
                ),
                ZStatusBadge(
                  kind: orderStatusKind(o.status),
                  label: orderStatusLabel(s, o.status),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(ZSpace.md),
      children: [
        LayoutBuilder(
          builder: (context, bounds) {
            if (bounds.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  stepperCard,
                  const SizedBox(height: ZSpace.md),
                  addressCard,
                  const SizedBox(height: ZSpace.md),
                  serviceCard,
                  const SizedBox(height: ZSpace.md),
                  specialistCard,
                  const SizedBox(height: ZSpace.md),
                  factsCard,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      addressCard,
                      const SizedBox(height: ZSpace.md),
                      serviceCard,
                      const SizedBox(height: ZSpace.md),
                      specialistCard,
                    ],
                  ),
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  flex: 7,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      stepperCard,
                      const SizedBox(height: ZSpace.md),
                      factsCard,
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: orderAccent),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Text(label, style: t.bodyMedium?.copyWith(color: z.muted)),
          ),
          Flexible(
            child: Text(
              value,
              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
