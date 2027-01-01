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
import 'order_documents.dart';
import 'order_hub.dart';
import 'order_photos.dart';
import 'order_review_summary.dart';
import 'order_contact_sheet.dart';
import 'order_sheets.dart';
import 'orders_api.dart';
import 'orders_controller.dart';
import 'orders_models.dart';
import 'orders_widgets.dart';
import 'problem_photos.dart';
import 'review_screen.dart';
import 'scope.dart';
import 'work_report.dart';

/// Screen №9 "История заказа": the order, its real history, the master's photos, documents and the actions the server allows.
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key, required this.orderId});
  final String orderId;
  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  OrderDetailController? _ctl;
  List<OrderDocument>? _docs;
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
      unawaited(_loadDocs());
    } else if (lang != _lang) {
      _ctl!.lang = lang;
      unawaited(_ctl!.load(silent: true));
    }
    _lang = lang;
  }

  Future<void> _loadDocs() async {
    try {
      final api = OrdersScope.of(context).api;
      final lang = Strings.of(context).lang;
      var d = await api.orderDocuments(widget.orderId);
      d = [for (final doc in d) doc.type == 'estimate' && doc.available && (doc.total ?? 0) == 0 ? await _pendingEstimate(api, doc, lang) : doc];
      if (mounted) setState(() => _docs = d);
    } on Object {
      if (mounted && _docs == null) setState(() => _docs = const []); // a failed re-read keeps the list
    }
  }

  /// The server's estimate total counts approved lines only, so it is 0 while the estimate waits for the customer.
  /// The waiting amount comes from the estimate's own lines; without it no amount is shown.
  Future<OrderDocument> _pendingEstimate(OrdersApi api, OrderDocument doc, String lang) async {
    int? sum;
    try {
      final estimate = await api.estimateDocument(widget.orderId, lang: lang);
      sum = estimate.lines.where((l) => l.status == 'proposed').fold<int>(0, (a, l) => a + l.amount);
    } on Object {
      // The row stays without an amount.
    }
    return OrderDocument(type: doc.type, available: true, updatedAt: doc.updatedAt, total: sum == null || sum == 0 ? null : sum);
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
    unawaited(_loadDocs());
    await _ctl!.load(silent: true);
  }

  void _watchEvents() { // a new server event (the business answered) makes the payment state stale
    final count = _ctl?.detail?.events.length ?? 0;
    if (_events != 0 && count != _events) unawaited(_loadPayment());
    _events = count;
    unawaited(_disputeWatch.see(BookingScope.of(context).api, widget.orderId, _ctl?.detail?.dispute));
  }

  Future<void> _estimate(OrderDetailData d) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EstimateScreen(orderId: d.card.id)));
    if (mounted) {
      unawaited(_ctl!.load(silent: true));
      unawaited(_loadDocs());
    }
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
      OrderSectionTitle(s['orHEvents']),
      _Timeline(events: d.events, current: !terminal),
      if (workReportApi(api) case final reports?) WorkReportSection(key: const ValueKey('work-report'), orderId: o.id, api: reports, revision: d),
      if (o.street.trim().isNotEmpty) OrderDestination(orderId: widget.orderId, address: o.address),
      if (problemPhotosApi(api) case final own?) ProblemPhotoSection(orderId: o.id, count: d.problemPhotoCount, api: own),
      OrderSectionTitle(s['orHPhotos']),
      WorkPhotoGallery(orderId: o.id, photos: d.photos, api: api),
      OrderSectionTitle(s['orHDocs']),
      OrderDocumentList(docs: _docs, onEstimate: () => _estimate(d)),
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

/// The vertical history (ref 11), oldest first. Only events the server recorded are rows; while the order is active
/// the latest one is the current step (ring marker, light-purple background). Nothing "upcoming" is invented.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.events, required this.current});
  final List<OrderEvent> events;
  final bool current;

  static const _known = {
    'create', 'confirm', 'decline', 'auto_decline', 'estimate_revised', 'dispute_cancelled', 'assign', 'accept', 'depart', 'arrive', 'start', 'complete', 'cancel', 'reschedule',
    'estimate_proposed', 'estimate_approved', 'estimate_rejected', 'estimate_withdrawn', 'completion_confirmed', 'dispute_opened',
    'dispute_resolved', 'dispute_rejected', 'review',
    'payment_claimed', 'payment_confirmed', 'payment_rejected', 'payment_return_requested', 'payment_return_sent', 'payment_return_rejected',
  };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final rows = [for (final e in events) if (_known.contains(e.code)) e];
    return Padding(
      key: const Key('history-timeline'),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++)
          _Row(
            event: rows[i],
            highlighted: current && i == rows.length - 1,
            detail: _detail(s, rows[i]),
          ),
      ]),
    );
  }

  String? _detail(Strings s, OrderEvent e) {
    final d = e.detail;
    if (d != null && d.isNotEmpty) {
      final fromDetail = switch (e.code) {
        'reschedule' => () {
            final t = DateTime.tryParse(d.length >= 16 ? d.substring(0, 16) : d);
            return t == null ? null : s['orEvNewTime'].replaceAll('{t}', dateTimeText(s, t));
          }(),
        'assign' => s['orEvMaster'].replaceAll('{n}', d),
        'cancel' || 'payment_rejected' || 'payment_return_rejected' => s['orEvReason'].replaceAll('{r}', d),
        _ => null,
      };
      if (fromDetail != null) return fromDetail;
    }
    // Generic outcome line for the main lifecycle steps (ref 11's step descriptions).
    return switch (e.code) {
      'create' || 'depart' || 'start' || 'complete' => s['orEvDesc_${e.code}'],
      _ => null,
    };
  }
}

/// One event of `127:103985`: a round mark, what happened and when; the current step is tinted.
class _Row extends StatelessWidget {
  const _Row({required this.event, required this.highlighted, required this.detail});
  final OrderEvent event;
  final bool highlighted;
  final String? detail;

  static const _bad = {'cancel', 'decline', 'auto_decline', 'dispute_opened', 'estimate_rejected', 'payment_rejected', 'payment_return_rejected'};

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final bad = _bad.contains(event.code);
    return Semantics(
      container: true,
      label: '${s['orEv_${event.code}']}, ${dateTimeText(s, event.at)}${detail == null ? '' : ', $detail'}${highlighted ? ', ${s['orHNow']}' : ''}',
      excludeSemantics: true,
      child: Container(
        key: highlighted ? const Key('timeline-current') : null,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(color: highlighted ? z.primarySoft : null, borderRadius: BorderRadius.circular(z.radiusControl)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: bad ? z.dangerBg : z.primary,
            child: ZV31Icon(bad ? ZV31Glyph.close : ZV31Glyph.check, size: 14, color: bad ? z.dangerFg : z.onPrimary),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
                Text(s['orEv_${event.code}'], style: ZV31Text.body.copyWith(color: z.ink)),
                Text(dateTimeText(s, event.at), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
              ]),
              if (detail != null) Text(detail!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ]),
          ),
        ]),
      ),
    );
  }
}
