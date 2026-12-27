import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../disputes/models.dart' show ControlApiException;
import '../finance/finance_api.dart';
import '../orders/orders_api.dart';
import 'finance_display.dart';
import 'localization/loc.dart';
import '../orders/orders_page_api.dart';
import 'control_order_map.dart';
import 'localization/wire_strings.dart';
import 'order_info_card.dart';
import 'order_parts.dart';
import 'order_presentation.dart';
import 'order_stepper.dart';
import 'orders_rows_views.dart' show SpecialistRating;
import 'strings.dart';
import 'control_palette.dart';

/// Overview tab: address and map, service, assigned specialist, the status stepper and the key facts.
class OrderOverviewTab extends StatelessWidget {
  const OrderOverviewTab({
    super.key,
    required this.order,
    required this.events,
    this.extras,
    this.extrasError,
    this.settlement,
    this.direct,
    this.masterLocation,
  });

  /// The live position of the master, shown under the address while it is shared.
  final Widget? masterLocation;

  /// The order's payment when it is direct: its status names who confirmed it.
  final FinancePayment? direct;

  /// Customer note, client name and specialist rating; null until loaded or without the backend / permission.
  final OrderExtras? extras;
  final Object? extrasError;

  /// Payment state of the order's latest intent; null without a payment.
  final OrderSettlement? settlement;

  final ControlOrder order;
  final List<AuditEvent>? events;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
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
          if (o.address.isNotEmpty || o.hasMapPoint) ...[
            const SizedBox(height: ZSpace.sm),
            MapActionButtons(latitude: o.latitude, longitude: o.longitude, address: o.address),
          ],
          if (o.hasMapPoint) ...[
            const SizedBox(height: ZSpace.md),
            ControlOrderMap(order: o),
          ],
          ?masterLocation,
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
              color: controlViolet,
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
                if (extras?.specialistRating case final rating?)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SpecialistRating(rating: rating),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          w.count('odReviews', extras!.specialistReviews),
                          style: t.bodySmall?.copyWith(color: z.muted),
                        ),
                      ),
                    ],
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
    final forbidden = extrasError is ControlApiException && (extrasError! as ControlApiException).forbidden;
    final clientCard = ZCard(
      key: const Key('detail-client'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OrderSectionTitle(Icons.person_outline, w['ordThClient']),
          const SizedBox(height: ZSpace.sm),
          Row(
            children: [
              OrderInitialAvatar(name: extras?.clientName, radius: 21, fontSize: 16),
              const SizedBox(width: ZSpace.sm),
              Expanded(
                child: Text(
                  extras == null ? (forbidden ? w['odNoAccess'] : '—') : (extras!.clientName ?? w['ordClientNone']),
                  style: t.titleSmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
    final factsCard = ZCard(
      key: const Key('detail-facts'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(w['odDetailsTitle'], style: t.titleMedium),
          const SizedBox(height: ZSpace.xs),
          OrderFactRow(Icons.notes_outlined, w['odNote'], (extras?.note ?? '').isEmpty ? (forbidden ? w['odNoAccess'] : '—') : extras!.note!),
          OrderFactRow(Icons.calendar_month_outlined, s['odWhen'], orderVisitTime(s, o)),
          OrderFactRow(Icons.schedule_outlined, s['odDuration'], orderDuration(s, o.slotMinutes)),
          OrderFactRow(Icons.payments_outlined, s['odCost'], orderPrice(s, o)),
          if (settlement != null)
            OrderFactRow(
              Icons.credit_card_outlined,
              s['payStatus'],
              directAwareStatus(Loc.of(context), settlement!.status, mode: direct?.mode, confirmedByRole: direct?.confirmedByRole),
            ),
          OrderFactRow(Icons.business_outlined, s['odCompany'], o.partnerName),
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
                  clientCard,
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
                      clientCard,
                      const SizedBox(height: ZSpace.md),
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
