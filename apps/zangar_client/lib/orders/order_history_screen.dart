import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_chat/zangar_chat.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../verticals/direction_closed.dart';
import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../booking/scope.dart';
import '../checkout/checkout_widgets.dart' show CheckoutAppBar;
import '../account/account_widgets.dart' show AccountGlyph;
import '../shell/support_screen.dart';
import '../disputes/thread_screens.dart';
import '../ui/feedback_section.dart' show DisputeScreen;
import 'work_result_screen.dart';
import '../ui/strings.dart';
import '../payments/order_payment_entry.dart';
import '../payments/order_promo_section.dart';
import '../payments/payments_api.dart';
import 'estimate_screen.dart';
import 'history_placeholder.dart';
import 'master_location_card.dart';
import 'order_chat.dart';
import 'order_destination.dart';
import 'order_dispute.dart';
import 'order_hub.dart';
import 'order_review_summary.dart';
import 'order_contact_sheet.dart';
import 'order_sheets.dart';
import 'order_timeline_screen.dart';
import 'orders_controller.dart';
import 'orders_models.dart';
import 'orders_widgets.dart';
import 'problem_photos.dart';
import 'review_screen.dart';
import 'scope.dart';
import 'work_report.dart';

/// The order: its status, facts and the actions the server allows; the history is [OrderTimelineScreen].
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key, required this.orderId});
  final String orderId;
  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  OrderDetailController? _ctl;
  String _lang = '';
  PaymentIntent? _payment;
  int _events = 0;
  late final _disputeWatch = DisputeWatch(() => mounted ? setState(() {}) : null);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = OrdersScope.of(context);
    final lang = Strings.of(context).lang;
    if (_ctl == null) {
      _ctl = OrderDetailController(scope.api, widget.orderId, pollInterval: scope.detailPoll)
        ..lang = lang
        ..addListener(_watchEvents)
        ..startPolling();
      unawaited(_loadPayment());
      unawaited(_ctl!.load());
    } else if (lang != _lang) {
      _ctl!.lang = lang;
      unawaited(_ctl!.load(silent: true));
    }
    _lang = lang;
  }

  @override
  void dispose() {
    _ctl?.dispose();
    super.dispose();
  }

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// A failed action: when the order changed under the user (409) the screen was already refreshed; say so instead of a generic error.
  void _report(Object? error) {
    if (error == null) return;
    final s = Strings.of(context);
    _snack(isDirectionClosed(error) ? s['hsClosedTitle'] : error is BookingApiException && error.code == 'account_blocked' ? s['accountBlocked'] : error is BookingApiException && error.status == 409 ? s['orActionState'] : s['orActionFailed']);
  }

  Future<void> _manage(OrderDetailData d) async {
    final choice = await showManageSheet(context, d.actions);
    if (choice == null || !mounted) return;
    switch (choice) {
      case ManageChoice.reschedule:
        await _reschedule(d);
      case ManageChoice.cancel:
        await _cancel(d);
      case ManageChoice.support:
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SupportScreen()));
    }
  }

  Future<void> _reschedule(OrderDetailData d) async {
    final s = Strings.of(context);
    final api = OrdersScope.of(context).api;
    final slot = await showRescheduleSheet(context, order: d.card);
    if (slot == null || !mounted) return;
    final err = await _ctl!.act(() => api.rescheduleOrder(d.card.id, slot));
    if (!mounted) return;
    if (err is SlotTaken) {
      _snack(s['orRescheduleTaken']);
    } else if (err != null) {
      _report(err);
    } else {
      OrdersScope.of(context).controller.invalidate();
      _snack(s['orRescheduleDone']);
      announce(context, s['orRescheduleDone']);
    }
  }

  Future<void> _cancel(OrderDetailData d) async {
    final s = Strings.of(context);
    final api = OrdersScope.of(context).api;
    final choice = await showCancelSheet(context, order: d.card);
    if (choice == null || !mounted) return;
    final err = await _ctl!.act(() => api.cancelOrder(d.card.id, reason: choice.reason, category: choice.category));
    if (!mounted) return;
    if (err != null) {
      _report(err);
    } else {
      OrdersScope.of(context).controller.invalidate();
      _snack(s['orCancelDone']);
      announce(context, s['orCancelDone']);
    }
  }

  Future<void> _confirm(OrderDetailData d) async {
    final api = OrdersScope.of(context).api;
    final err = await _ctl!.act(() => api.confirmOrderCompletion(d.card.id));
    if (mounted) _report(err);
  }

  Future<void> _contact(OrderDetailData d) async {
    // `contact` is allowed only with an assigned master on an active order: exactly when the chat is open.
    final chat = ChatScope.maybeOf(context);
    if (chat != null) {
      await Navigator.of(context).push(orderChatRoute(chat, d));
      return;
    }
    final s = Strings.of(context);
    if (await showContactSheet(context, d.card) && mounted) _snack(s['orContactSent']);
  }

  Future<void> _dispute(OrderDetailData d) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DisputeScreen(bookingId: d.card.id, order: d.card, initialReason: disputeReasonFor(d.card.status))));
    if (mounted) unawaited(_ctl!.load(silent: true));
  }

  Future<void> _openWorkResult(OrderDetailData d) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ListenableBuilder(listenable: _ctl!, builder: (_, _) => WorkResultScreen(detail: _ctl!.detail ?? d, onConfirm: () => _confirm(d), onDispute: () => _dispute(d)))),
    );
    if (mounted) unawaited(_ctl!.load(silent: true));
  }

  Future<void> _openDisputeThread(OrderDetailData d) async {
    final dispute = d.dispute;
    if (dispute == null) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DisputeThreadScreen(bookingId: d.card.id, dispute: dispute),
    ));
    if (mounted) unawaited(_ctl!.load(silent: true));
  }

  Future<void> _openPayment(OrderDetailData d) async {
    await openOrderPayment(context, orderPaymentsApi(OrdersScope.of(context).api), d.card);
    if (!mounted) return;
    unawaited(_loadPayment());
    unawaited(_ctl!.load(silent: true));
  }

  Future<void> _loadPayment() async {
    try {
      final p = await orderPaymentsApi(OrdersScope.of(context).api).orderPayment(widget.orderId);
      if (mounted) setState(() => _payment = p);
    } on Object {
      // A failed re-read keeps what is shown.
    }
  }

  /// A realtime signal about this order: everything is re-read quietly.
  Future<void> _live() async {
    if (_ctl!.busy) return; // the action re-reads when it ends
    unawaited(_loadPayment());
    await _ctl!.load(silent: true);
  }

  void _watchEvents() { // a new server event (the business answered) makes the payment state stale
    final count = _ctl?.detail?.events.length ?? 0;
    if (_events != 0 && count != _events) unawaited(_loadPayment());
    _events = count;
    unawaited(_disputeWatch.see(BookingScope.of(context).api, widget.orderId, _ctl?.detail?.dispute));
  }

  /// `127:103985`: the events, the photos by stage and the documents.
  Future<void> _openTimeline(OrderDetailData d) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderTimelineScreen(ctl: _ctl!, opened: d, onEstimate: _estimate)));
  }

  Future<void> _estimate(OrderDetailData d) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EstimateScreen(orderId: d.card.id)));
    if (mounted) unawaited(_ctl!.load(silent: true));
  }

  Future<void> _rate(OrderDetailData d) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReviewScreen(orderId: d.card.id)));
    if (mounted) {
      OrdersScope.of(context).controller.invalidate();
      unawaited(_ctl!.load(silent: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final ctl = _ctl!;
    return RealtimeRefresh(topics: const {RealtimeTopics.order, RealtimeTopics.payment, RealtimeTopics.review}, bookingId: widget.orderId, onRefresh: _live, child: Scaffold(
      key: const Key('order-history'),
      backgroundColor: ZV31.of(context).bg,
      body: ListenableBuilder(
        listenable: ctl,
        builder: (context, _) {
          final d = ctl.detail;
          return Column(children: [
            CheckoutAppBar(title: d == null ? s[ctl.loading ? 'orHTitle' : 'order'] : s['orNumber'].replaceAll('{n}', d.card.orderNumber)),
            Expanded(
              child: d == null
                  ? HistoryPlaceholder(ctl: ctl)
                  : RefreshIndicator(
                      onRefresh: () => ctl.load(silent: true),
                      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 20), children: _content(context, d, ctl)),
                    ),
            ),
            if (d != null) _bottomBar(context, d, ctl),
          ]);
        },
      ),
    ));
  }

  List<Widget> _content(BuildContext context, OrderDetailData d, OrderDetailController ctl) {
    final s = Strings.of(context);
    final api = OrdersScope.of(context).api;
    final o = d.card;
    final terminal = o.tab != OrdersTab.active;
    Widget inset(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 10), child: child);
    return [
      const SizedBox(height: 4),
      inset(OrderStatusCard(detail: d, disputeInfo: _disputeWatch.of(d.dispute))),
      if (hasOpenWorkDispute(d)) inset(DisputeThreadRow(onTap: () => _openDisputeThread(d))),
      inset(OrderFactsCard(order: o, decided: completedByDecision(d))),
      // The frame draws the master once: the chat row, or the plain row while there is no chat to offer.
      OrderChatEntry(key: const ValueKey('order-chat-entry'), detail: d, fallback: d.master == null ? null : inset(OrderMasterRow(master: d.master!))),
      if (o.status == BookingStatus.enRoute) MasterLocationCard(orderId: o.id, revision: d),
      if (!terminal || d.completionConfirmedAt != null)
        OrderPromoSection(key: const ValueKey('order-promo'), api: orderPaymentsApi(api), orderId: o.id, revision: d, onChanged: () => ctl.load(silent: true)),
      inset(ZV31ListRow(
        key: const Key('history-events'),
        leading: AccountGlyph(icon: Icons.schedule_rounded, color: ZV31.of(context).ink),
        title: s['orHTitle'],
        subtitle: lastEventLine(s, d.events),
        onTap: () => _openTimeline(d),
      )),
      if (workReportApi(api) case final reports?) WorkReportSection(key: const ValueKey('work-report'), orderId: o.id, api: reports, revision: d),
      if (o.street.trim().isNotEmpty) OrderDestination(orderId: widget.orderId, address: o.address),
      if (problemPhotosApi(api) case final own?) ProblemPhotoSection(orderId: o.id, count: d.problemPhotoCount, api: own),
      if (d.actions.confirmCompletion || o.tab == OrdersTab.completed)
        inset(ZV31ListRow(
          key: const Key('order-docs'),
          leading: AccountGlyph(icon: Icons.description_outlined, color: ZV31.of(context).ink),
          title: s['orHDocs'],
          subtitle: '${s['orHDocEstimate']} · ${s['orHDocAct']}',
          onTap: () => _openTimeline(d),
        )),
      if (d.review != null) ...[OrderSectionTitle(s['orHReview']), OrderReviewSummary(review: d.review!)],
      const SizedBox(height: 10),
      if (offersDisputeRow(d)) inset(DisputeOpenRow(onTap: () => _dispute(d))),
      inset(ZV31ListRow(
        key: const Key('history-help'),
        leading: AccountGlyph(icon: Icons.help_outline_rounded, color: ZV31.of(context).ink),
        title: s['hubHelp'],
        subtitle: s['orHelpButton'],
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SupportScreen())),
      )),
    ];
  }

  /// The dock: the step the order waits for is the filled button, everything else the server allows follows as text.
  Widget _bottomBar(BuildContext context, OrderDetailData d, OrderDetailController ctl) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final a = d.actions;
    final dispute = d.dispute;
    final busy = ctl.busy;
    final actions = <(Key, String, VoidCallback?)>[
      if (disputeMainCall(d) case final label?) (const Key('history-dispute'), s[label], () => _dispute(d)),
      if (a.estimatePending) (const Key('history-estimate'), s['orHEstimate'], () => _estimate(d)),
      if (a.confirmCompletion) (const Key('history-work-result'), s['workResultTitle'], busy ? null : () => _openWorkResult(d)),
      if (d.completionConfirmedAt != null && (d.card.finalPrice ?? 0) > 0) (const Key('history-pay'), orderPaymentButtonLabel(s, _payment), () => _openPayment(d)),
      if (dispute != null) (Key(dispute.status == 'open' ? 'history-dispute-open' : 'history-dispute-thread'), s['thOpenThread'], () => _openDisputeThread(d)),
      if (a.contact) (const Key('history-contact'), s['orHContact'], busy ? null : () => _contact(d)),
      if (a.review) (const Key('history-rate'), s['orHRateCta'], () => _rate(d)),
      if (a.any) (const Key('history-manage'), s['orHManage'], busy ? null : () => _manage(d)),
      if (a.dispute) (const Key('history-dispute'), s['orHDispute'], () => _dispute(d)),
    ];
    if (actions.isEmpty) return const SizedBox.shrink();
    Widget button(int i) {
      final (key, label, onPressed) = actions[i];
      // Managing an order is never the screen's main call, even when it is the only one.
      if (i == 0 && key == const Key('history-manage')) return OutlinedButton(key: key, onPressed: onPressed, child: Text(label, textAlign: TextAlign.center));
      if (i == 0) return GradientPill(key: key, label: label, onPressed: onPressed);
      return TextButton(key: key, onPressed: onPressed, child: Text(label, textAlign: TextAlign.center));
    }

    return DecoratedBox(
      decoration: BoxDecoration(color: z.surface, border: Border(top: BorderSide(color: z.divider))),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (var i = 0; i < actions.length; i++) button(i)]),
          ),
        ),
      ),
    );
  }
}
