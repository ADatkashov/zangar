import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_states.dart';
import '../access/partner_access.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../payments/orders_payments.dart';
import 'closed_order_body.dart';
import 'estimates_section.dart';
import 'feedback_section.dart';
import 'master_location_card.dart';
import 'order_dispute.dart';
import 'order_history_screen.dart';
import 'order_inline_photos.dart';
import 'order_map_preview.dart';
import 'order_payment_section.dart';
import 'order_presentation.dart';
import 'order_problem_photos.dart';
import 'order_rows.dart';
import 'order_v31.dart';
import 'order_work_screen.dart';
import 'price_format.dart';
import 'strings.dart';
import 'work_report_controller.dart';

/// Every order state the «before the start» view does not cover: the new request's details, the work under way
/// (BZ-V3-035), the finished order (BZ-V3-037) and the closed one (BZ-V3-058).
class OrderStatusView extends StatelessWidget {
  const OrderStatusView({
    super.key,
    required this.order,
    required this.api,
    required this.busy,
    required this.events,
    required this.work,
    required this.specialist,
    required this.onSpecialist,
    required this.onCallSpecialist,
    required this.onCall,
    required this.callMessage,
    required this.onReschedule,
    required this.orderMapBuilder,
    required this.message,
    this.conflict = false,
    required this.footer,
    this.dispute,
    this.onEstimatesChanged,
    this.estimates,
    this.declinedView = false,
    this.onDeclined,
  });

  /// The proposals of an order under way; null until they are read.
  final List<OrderEstimate>? estimates;

  /// BZ-V3-160: the order as opened from its declined extra.
  final bool declinedView;
  final VoidCallback? onDeclined;

  final Order order;
  final OrdersApi api;
  final bool busy;
  final List<OrderEvent> events;
  final WorkReportController? work;
  final Specialist? specialist;

  /// Opens the assigned specialist; null while there is nothing to open.
  final VoidCallback? onSpecialist;
  final VoidCallback? onCallSpecialist;
  final VoidCallback onCall;
  final String? callMessage;
  final VoidCallback onReschedule;
  final OrderMapBuilder? orderMapBuilder;
  final String? message;

  /// The order changed elsewhere and was read again (frame 190).
  final bool conflict;

  /// The actions the role may take now.
  final Widget footer;

  final Future<void> Function()? onEstimatesChanged;

  /// The open dispute of an order in progress.
  final OrderDispute? dispute;

  bool get _underWay => const {OrderStatus.accepted, OrderStatus.enRoute, OrderStatus.arrived, OrderStatus.inProgress}.contains(order.status);

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final closed = isClosedWithoutWork(order);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          ZV31AppBar.back(title: s['incomingHeader'], backLabel: s['back'], onBack: () => Navigator.of(context).maybePop()),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                if (conflict) Padding(padding: const EdgeInsets.only(bottom: 12), child: BizBanner(key: const Key('order-message'), glyph: ZV31Glyph.alert, title: s['conflictTitle'], body: s['conflictBody'])),
                ...closed ? _closed(context, s) : _open(context, s, z),
              ],
            ),
          ),
        ]),
      ),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        if (message != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text(message!, key: const Key('order-message'), style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg)),
          ),
        footer,
      ]),
    );
  }

  String _clock(DateTime at) => '${'${at.hour}'.padLeft(2, '0')}:${'${at.minute}'.padLeft(2, '0')}';

  DateTime? _at(String action) => events.where((e) => e.action == action).lastOrNull?.at;

  String _when(Strings s) {
    final started = order.status == OrderStatus.inProgress ? _at('start') : null;
    if (started != null) return s['startedAt'].replaceAll('{t}', _clock(started));
    final done = order.status == OrderStatus.completed ? _at('complete') : null;
    if (done != null) return formatDayTime(s, done);
    return formatSlotRange(s, order.slot, order.slotMinutes);
  }

  Widget _headline(Strings s, String when, {String? price}) => OrderHeadline(
    order: order,
    when: when,
    price: price,
    badge: _underWay
        ? ZV31StatusTag(statusLabel(s, order.status), key: const Key('order-status'), tone: ZV31Tone.info)
        : ZStatusBadge(
      key: const Key('order-status'),
      kind: kindOf(order.status),
      label: switch (order.status) {
        OrderStatus.cancelled => s['closedPillCancelled'],
        OrderStatus.declined => s['closedPillDeclined'],
        _ => statusLabel(s, order.status),
      },
    ),
  );

  Widget? _customer(BuildContext context) => order.customerName == null
      ? null
      : OrderCustomerRow(order: order, busy: busy, onCall: onCall, callMessage: callMessage);

  Widget _specialistRow(Strings s, {bool call = true}) => KeyedSubtree(
    key: const Key('order-specialist'),
    child: OrderRow(
      rowKey: const Key('order-specialist-open'),
      leading: OrderAvatar(order.specialistName ?? ''),
      title: order.specialistName ?? specialist?.name ?? s['notAssigned'],
      subtitle: switch (order.status) {
        OrderStatus.enRoute => s['masterOnTheWay'],
        OrderStatus.arrived || OrderStatus.inProgress => s['masterOnSite'],
        _ => s['specialist'],
      },
      onTap: onSpecialist,
      action: !call || onCallSpecialist == null
          ? null
          : IconButton(key: const Key('order-call-specialist'), tooltip: s['callCustomer'], onPressed: busy ? null : onCallSpecialist, icon: const Icon(Icons.call_outlined)),
    ),
  );

  Widget _historyRow(BuildContext context, Strings s) => OrderRow(
    rowKey: const Key('history-open'),
    leading: const OrderIconTile(Icons.history),
    title: s['historyTitle'],
    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderHistoryScreen(api: api, order: order))),
  );

  /// BZ-V3-035: rows only; the map opens from the address, photos from «Фотоотчёт».
  List<Widget> _inWork(BuildContext context, Strings s, ZV31 z) {
    final (done, stage) = switch (order.status) {
      OrderStatus.accepted => (2, 'masterAccepted'),
      OrderStatus.enRoute => (3, 'masterOnTheWay'),
      OrderStatus.arrived => (3, 'masterOnSite'),
      _ => (4, 'workUnderWay'),
    };
    final customer = _customer(context);
    final items = estimates ?? const <OrderEstimate>[];
    final approved = items.where((e) => e.status == EstimateStatus.approved).fold<int>(0, (a, e) => a + e.amountTenge);
    final agreed = agreedTenge(order, items);
    final declined = declinedView ? declinedExtra(order, items) : null;
    return [
      _headline(s, _when(s), price: approved > 0 ? formatPrice(approved) : null),
      if (dispute != null) OrderDisputeBanner(dispute!),
      if (dispute == null && declined != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: BizBanner(
            key: const Key('order-declined-banner'),
            glyph: ZV31Glyph.wifiOff,
            title: s['estimateDeclinedTitle'].replaceAll('{amount}', formatPrice(declined.amountTenge)),
            body: s['estimateDeclinedBody'].replaceAll('{amount}', formatPrice(agreed!)),
          ),
        ),
      OrderProgress(done: done, label: s[stage]),
      const SizedBox(height: 12),
      if (order.specialistId != null) _specialistRow(s, call: false),
      if (order.status == OrderStatus.enRoute) MasterLocationCard(key: ValueKey('location-${order.id}'), api: api, orderId: order.id),
      const SizedBox(height: 12),
      if (customer != null) ...[customer, Divider(height: 1, color: z.divider)],
      OrderAddressRow(order: order, route: false),
      if (order.specialistId == null) _specialistRow(s, call: false),
      OrderWorkRow(controller: work, writable: true),
      OrderClientRequestRow(order: order, api: api),
      if (order.specialistId != null) ...[
        OrderHeading(s['estimateAndReport']),
        EstimatesSection(
          key: ValueKey('estimates-${order.id}-${order.status.name}'),
          orderId: order.id,
          api: api,
          order: order,
          showHeading: false,
          onChanged: onEstimatesChanged,
          orderRows: true,
          onDeclined: declinedView ? null : onDeclined,
          hideDeclined: declinedView,
        ),
        Divider(height: 1, color: z.divider),
        OrderPhotoReportRow(key: ValueKey('report-${order.id}'), api: api, order: order),
        Divider(height: 1, color: z.divider),
      ],
      ZV31ListRow(
        key: const Key('history-open'),
        title: s['historyTitle'],
        leading: const OrderIconTile(Icons.schedule_outlined),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderHistoryScreen(api: api, order: order))),
      ),
    ];
  }

  List<Widget> _open(BuildContext context, Strings s, ZV31 z) {
    if (_underWay) return _inWork(context, s, z);
    final access = PartnerAccessScope.of(context);
    final completed = order.status == OrderStatus.completed;
    final assigned = order.specialistId != null;
    final payments = paymentsOf(api);
    final customer = _customer(context);
    return [
      _headline(s, _when(s)),
      if (order.canDecide && order.decisionDeadline != null) ...[
        const SizedBox(height: 8),
        DecisionDeadlineLabel(key: const Key('order-decision-deadline'), deadline: order.decisionDeadline!),
      ],
      // Direct payment: a finished order's money comes right after the order itself.
      if (completed && payments != null && access.canHandlePayments) ...[
        const SizedBox(height: 16),
        OrderPaymentSection(key: ValueKey('payment-${order.id}'), api: payments, orderId: order.id, orderNumber: order.orderNumber),
      ],
      const SizedBox(height: 8),
      if (assigned) _specialistRow(s),
      if (customer != null) ...[customer, Divider(height: 1, color: z.divider)],
      OrderAddressRow(order: order),
      OrderMapPreview(order: order, builder: orderMapBuilder),
      if (!assigned && !order.canDecide) _specialistRow(s),
      OrderNote(order.note),
      OrderProblemPhotos(key: ValueKey('problem-${order.id}'), api: api, order: order),
      OrderWorkRow(controller: work, writable: false),
      // A pending request can also be moved before it is taken.
      if (order.canDecide && order.canReschedule && access.canDecideOrders)
        OrderRow(rowKey: const Key('order-reschedule-row'), leading: const OrderIconTile(Icons.calendar_today_outlined), title: s['rescheduleDateTime'], onTap: busy ? null : onReschedule),
      if (assigned) ...[
        OrderHeading(s['estimateAndReport']),
        EstimatesSection(key: ValueKey('estimates-${order.id}-${order.status.name}'), orderId: order.id, api: api, order: order, showHeading: false, onChanged: onEstimatesChanged),
        const SizedBox(height: 8),
        OrderInlinePhotos(key: ValueKey('photos-${order.id}'), api: api, order: order),
      ],
      if (completed) ...[
        OrderHeading(s['afterOrder']),
        FeedbackSection(orderId: order.id, api: api, orderNumber: order.orderNumber, serviceTitle: order.serviceTitle, priceLabel: priceText(s, order)),
      ],
      const SizedBox(height: 8),
      _historyRow(context, s),
    ];
  }

  List<Widget> _closed(BuildContext context, Strings s) {
    final customer = _customer(context);
    return [
      _headline(s, s['wasPlanned'].replaceAll('{when}', formatSlotRange(s, order.slot, order.slotMinutes))),
      const SizedBox(height: 12),
      ClosedOrderBody(
        key: ValueKey('closed-${order.id}-${order.status.name}'),
        order: order,
        api: api,
        contact: [
          ?customer,
          OrderAddressRow(order: order, route: false),
        ],
        details: [
          if (order.specialistId != null) _specialistRow(s),
          OrderMapPreview(order: order, builder: orderMapBuilder),
          OrderProblemPhotos(key: ValueKey('problem-${order.id}'), api: api, order: order),
          OrderWorkRow(controller: work, writable: false),
          if (order.specialistId != null) OrderInlinePhotos(key: ValueKey('photos-${order.id}'), api: api, order: order),
        ],
      ),
    ];
  }
}
