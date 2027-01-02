import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_maps_launcher/zangar_maps_launcher.dart';

import '../disputes/models.dart' show ControlApiException;
import '../finance/finance_api.dart';
import '../orders/orders_api.dart';
import 'finance_display.dart';
import 'localization/loc.dart';
import 'localization/orders_v31_loc.dart';
import '../orders/orders_page_api.dart';
import 'control_order_map.dart';
import 'localization/wire_strings.dart';
import 'order_presentation.dart';
import 'order_stepper.dart';
import 'order_v31.dart';
import 'orders_rows_views.dart' show SpecialistRating;
import 'strings.dart';

/// Overview tab (Figma 127:248460): the order facts and the address beside the progress of the order.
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
    this.onChat,
    this.phoneActions,
  });

  /// Cancel and reschedule under the phone overview.
  final Widget? phoneActions;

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

  /// Opens the messages of the order; null when the server has no chat for the operator.
  final VoidCallback? onChat;

  @override
  Widget build(BuildContext context) => OrderV31Theme(builder: _tab);

  Widget _tab(BuildContext context) {
    final s = Strings.of(context);
    final w = WireStrings.of(context);
    final o = order;
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final forbidden = extrasError is ControlApiException && (extrasError! as ControlApiException).forbidden;
    final note = (extras?.note ?? '').isEmpty ? (forbidden ? w['odNoAccess'] : '—') : extras!.note!;
    final client = extras == null ? '—' : extras!.clientName ?? w['ordClientNone'];
    if (MediaQuery.sizeOf(context).width < 600) {
      // Frame 127:252021: the facts as rows, the nearest steps and the actions.
      return OrderTabBody31(
        child: Column(
          key: const Key('detail-facts'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            OrderLine31(s['odCompany'], o.partnerName),
            OrderLine31(s['ordersThSpecialist'], o.specialistName ?? s['noSpecialist']),
            OrderLine31(w['ordThClient'], client),
            OrderLine31(s['ordersThAddress'], o.address),
            OrderLine31(s['odWhen'], orderVisitTime(s, o)),
            OrderLine31(s['odCost'], orderPrice(s, o)),
            const SizedBox(height: 8),
            Text(s['odProgress'], style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
            OrderStepper(order: o, events: events ?? const <AuditEvent>[], nearOnly: true),
            const SizedBox(height: 8),
            ?phoneActions,
          ],
        ),
      );
    }
    final factsCard = OrderCard31(
      key: const Key('detail-facts'),
      title: orderV31Text(context, 'order'),
      children: [
        OrderLine31(s['odCompany'], o.partnerName),
        OrderLine31(
          s['ordersThSpecialist'],
          o.specialistName ?? s['noSpecialist'],
          trailing: extras?.specialistRating == null ? null : SpecialistRating(rating: extras!.specialistRating!),
        ),
        if (extras?.specialistRating != null)
          Text(w.count('odReviews', extras!.specialistReviews), textAlign: TextAlign.end, style: muted),
        Row(
          children: [
            Text(w['ordThClient'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                client,
                key: const Key('detail-summary-client'),
                textAlign: TextAlign.end,
                style: ZV31Text.bodyStrong.copyWith(color: z.ink),
              ),
            ),
            if (onChat != null)
              IconButton(
                key: const Key('detail-summary-chat'),
                tooltip: s['odTabMessages'],
                onPressed: onChat,
                icon: Icon(Icons.chat_bubble_outline, size: 20, color: z.primary),
              ),
          ],
        ),
        OrderLine31(s['ordersThAddress'], o.address),
        OrderLine31(s['odWhen'], orderVisitTime(s, o)),
        OrderLine31(s['odDuration'], orderDuration(s, o.slotMinutes)),
        OrderLine31(s['odCost'], orderPrice(s, o)),
        if (settlement != null)
          OrderLine31(
            s['payStatus'],
            directAwareStatus(Loc.of(context), settlement!.status, mode: direct?.mode, confirmedByRole: direct?.confirmedByRole),
          ),
        const SizedBox(height: 8),
        OrderQuote31(title: orderV31Text(context, 'comment'), text: note),
      ],
    );
    final addressCard = OrderCard31(
      key: const Key('detail-address'),
      title: s['odAddress'],
      children: [
        Text(o.address, style: ZV31Text.body.copyWith(color: z.ink)),
        if (o.address.isNotEmpty || o.hasMapPoint) ...[
          const SizedBox(height: 12),
          MapActionButtons(latitude: o.latitude, longitude: o.longitude, address: o.address),
        ],
        if (o.hasMapPoint) ...[const SizedBox(height: 12), ControlOrderMap(order: o)],
        ?masterLocation,
      ],
    );
    final stepperCard = OrderCard31(
      key: const Key('detail-stepper'),
      title: s['odProgress'],
      children: [OrderStepper(order: o, events: events ?? const <AuditEvent>[])],
    );
    return OrderTabBody31(
      child: OrderColumns31(endWidth: 340, start: [factsCard, addressCard], end: [stepperCard]),
    );
  }
}
