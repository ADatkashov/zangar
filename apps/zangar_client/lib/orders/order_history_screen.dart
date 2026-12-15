import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../booking/http_backend.dart' show BookingApiException;
import '../booking/models.dart';
import '../booking/scope.dart' show BookingScope;
import '../checkout/checkout_common.dart' show networkImage, whenLabel;
import '../disputes/thread_screens.dart';
import '../ui/feedback_section.dart' show DisputeScreen;
import 'work_result_screen.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import '../payments/payment_screen.dart';
import '../payments/payments_api.dart';
import 'estimate_screen.dart';
import 'order_photos.dart';
import 'order_sheets.dart';
import 'orders_controller.dart';
import 'orders_models.dart';
import 'orders_widgets.dart';
import 'review_screen.dart';
import 'scope.dart';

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = OrdersScope.of(context);
    final lang = Strings.of(context).lang;
    if (_ctl == null) {
      _ctl = OrderDetailController(scope.api, widget.orderId, pollInterval: scope.detailPoll)
        ..lang = lang
        ..startPolling();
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
      final d = await OrdersScope.of(context).api.orderDocuments(widget.orderId);
      if (mounted) setState(() => _docs = d);
    } on Object {
      if (mounted) setState(() => _docs = const []);
    }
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
    _snack(error is BookingApiException && error.status == 409 ? s['orActionState'] : s['orActionFailed']);
  }

  Future<void> _manage(OrderDetailData d) async {
    final choice = await showManageSheet(context, d.actions);
    if (choice == null || !mounted) return;
    switch (choice) {
      case ManageChoice.reschedule:
        await _reschedule(d);
      case ManageChoice.cancel:
        await _cancel(d);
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
    final s = Strings.of(context);
    if (await showContactSheet(context, d.card) && mounted) _snack(s['orContactSent']);
  }

  Future<void> _dispute(OrderDetailData d) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DisputeScreen(bookingId: d.card.id, order: d.card)));
    if (mounted) unawaited(_ctl!.load(silent: true));
  }

  Future<void> _openWorkResult(OrderDetailData d) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => WorkResultScreen(detail: d, onConfirm: () => _confirm(d), onDispute: () => _dispute(d))),
    );
    if (mounted) unawaited(_ctl!.load(silent: true));
  }

  Future<void> _openDisputeThread(OrderDetailData d) async {
    final dispute = d.dispute;
    if (dispute == null) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DisputeThreadScreen(bookingId: d.card.id, dispute: dispute, orderNumber: d.card.orderNumber, serviceTitle: d.card.serviceTitle, imageUrl: d.card.imageUrl),
    ));
    if (mounted) unawaited(_ctl!.load(silent: true));
  }

  Future<void> _openPayment(OrderDetailData d) async {
    final api = OrdersScope.of(context).api;
    final paymentsApi = api is PaymentsApi ? api as PaymentsApi : const NotConnectedPaymentsApi();
    final s = Strings.of(context);
    final now = BookingScope.of(context).now();
    final card = d.card;
    final minutes = card.slotEnd?.difference(card.slot).inMinutes ?? 60;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PaymentScreen(
        api: paymentsApi,
        orderId: card.id,
        orderNumber: card.orderNumber,
        amountTenge: card.finalPrice ?? 0,
        serviceTitle: card.serviceTitle,
        serviceCategory: card.category,
        slotLabel: whenLabel(s, card.slot, minutes, DateTime(now.year, now.month, now.day)),
        streetLabel: [card.street, if (card.apartment.trim().isNotEmpty) '${s['apartment']} ${card.apartment.trim()}'].join(', '),
        imageUrl: card.imageUrl,
      ),
    ));
    if (mounted) unawaited(_ctl!.load(silent: true));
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
    final c = ZHomeColors.of(context);
    final ctl = _ctl!;
    return Scaffold(
      key: const Key('order-history'),
      backgroundColor: c.page,
      body: LayoutBuilder(builder: (context, box) {
        return ZHomeScale(
          unit: ZHomeScale.unitFor(box.maxWidth),
          child: Builder(builder: (context) {
            final u = context.hpx;
            return SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: ctl,
                builder: (context, _) {
                  final d = ctl.detail;
                  return Column(children: [
                    ZCheckoutHeader(title: s['orHTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                    Expanded(
                      child: d == null
                          ? _Placeholder(ctl: ctl)
                          : RefreshIndicator(
                              onRefresh: () => ctl.load(silent: true),
                              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: EdgeInsets.only(bottom: u(40)), children: _content(context, d, ctl)),
                            ),
                    ),
                    if (d != null) _bottomBar(context, d, ctl),
                  ]);
                },
              ),
            );
          }),
        );
      }),
    );
  }

  List<Widget> _content(BuildContext context, OrderDetailData d, OrderDetailController ctl) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final api = OrdersScope.of(context).api;
    final o = d.card;
    final terminal = o.tab != OrdersTab.active;
    return [
      SizedBox(height: u(20)),
      _ServiceCard(order: o),
      if (d.master != null) _MasterRow(master: d.master!),
      if (d.actions.confirmCompletion || d.actions.dispute || d.actions.estimatePending || d.dispute != null || d.completionConfirmedAt != null)
        _CompletionBlock(detail: d, busy: ctl.busy, onWorkResult: () => _openWorkResult(d), onDispute: () => _dispute(d), onEstimate: () => _estimate(d), onPay: () => _openPayment(d), onDisputeThread: () => _openDisputeThread(d)),
      OrderSectionTitle(s['orHEvents']),
      _Timeline(events: d.events, current: !terminal),
      OrderSectionTitle(s['orHPhotos']),
      WorkPhotoGallery(orderId: o.id, photos: d.photos, api: api),
      OrderSectionTitle(s['orHDocs']),
      _Documents(docs: _docs, onEstimate: () => _estimate(d)),
      if (d.review != null) ...[OrderSectionTitle(s['orHReview']), _ReviewSummary(review: d.review!)],
      if (d.actions.review)
        Padding(padding: EdgeInsets.fromLTRB(u(45), u(34), u(45), 0), child: GradientPill(key: const Key('history-rate'), label: s['orHRateCta'], icon: Icons.star_rounded, onPressed: () => _rate(d))),
      SizedBox(height: u(10)),
      ColoredBox(color: c.page, child: const SizedBox(height: 1)),
    ];
  }

  Widget _bottomBar(BuildContext context, OrderDetailData d, OrderDetailController ctl) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final a = d.actions;
    if (!a.contact && !a.any) return const SizedBox.shrink();
    return Container(
      padding: EdgeInsets.fromLTRB(u(45), u(20), u(45), u(20)),
      decoration: BoxDecoration(color: c.navBar, border: Border(top: BorderSide(color: c.cardBorder))),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (a.contact) GradientPill(key: const Key('history-contact'), label: s['orHContact'], icon: Icons.chat_bubble_outline_rounded, onPressed: ctl.busy ? null : () => _contact(d)),
          if (a.contact && a.any) SizedBox(height: u(14)),
          if (a.any) ZSoftButton(buttonKey: const Key('history-manage'), label: s['orHManage'], onPressed: ctl.busy ? null : () => _manage(d)),
        ]),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.ctl});
  final OrderDetailController ctl;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    if (ctl.loading) return Center(key: const Key('history-loading'), child: Semantics(label: s['rvSending'], child: const CircularProgressIndicator()));
    return Center(
      child: Padding(
        padding: EdgeInsets.all(u(60)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(ctl.notFound ? Icons.search_off_rounded : Icons.cloud_off_rounded, color: c.hint, size: u(120)),
          SizedBox(height: u(20)),
          Text(ctl.notFound ? s['orHNotFound'] : s['orHLoadFailed'], key: const Key('history-error'), textAlign: TextAlign.center, style: zHomeText(size: u(38), weight: FontWeight.w800, color: c.ink)),
          if (!ctl.notFound) ...[SizedBox(height: u(24)), GradientPill(key: const Key('history-retry'), label: s['retry'], compact: true, onPressed: ctl.load)],
        ]),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.order});
  final OrderCardData order;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final o = order;
    final img = networkImage(o.imageUrl, cacheKey: 'order-${o.id}-${o.serviceId}');
    final price = o.finalPrice != null ? formatPrice(o.finalPrice!) : null;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Container(
        key: const Key('history-service-card'),
        padding: EdgeInsets.all(u(30)),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(40)), border: Border.all(color: c.cardBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(s['orNumber'].replaceAll('{n}', o.orderNumber), key: const Key('history-number'), style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink))),
            OrderStatusBadge(status: o.status),
          ]),
          SizedBox(height: u(20)),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(borderRadius: BorderRadius.circular(u(26)), child: SizedBox(width: u(170), height: u(170), child: ColoredBox(color: c.tile, child: img ?? Icon(Icons.home_repair_service_outlined, color: c.icon, size: u(60))))),
            SizedBox(width: u(26)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.serviceTitle, style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                if (o.category != null) Text(o.category!, style: zHomeText(size: u(26), color: c.hint)),
                SizedBox(height: u(8)),
                Text(intervalText(s, o.slot, o.slotEnd), style: zHomeText(size: u(26), weight: FontWeight.w600, color: c.ink)),
                Text(o.address, style: zHomeText(size: u(26), color: c.hint, height: 1.25)),
                if (price != null) Padding(padding: EdgeInsets.only(top: u(6)), child: Text('${s['orFinalCost']}: $price', style: zHomeText(size: u(28), weight: FontWeight.w800, color: c.price))),
              ]),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _MasterRow extends StatelessWidget {
  const _MasterRow({required this.master});
  final OrderMasterInfo master;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final img = networkImage(master.photoUrl, cacheKey: 'master-${master.name}');
    return Padding(
      padding: EdgeInsets.fromLTRB(u(40), u(20), u(40), 0),
      child: Container(
        padding: EdgeInsets.all(u(24)),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder)),
        child: Row(children: [
          ClipOval(child: SizedBox(width: u(110), height: u(110), child: ColoredBox(color: c.tile, child: img ?? Icon(Icons.person_rounded, color: c.icon, size: u(60))))),
          SizedBox(width: u(24)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['orHMaster'], style: zHomeText(size: u(24), color: c.hint)),
              Text(master.name, key: const Key('history-master'), style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
              if (master.specialty != null) Text(master.specialty!, style: zHomeText(size: u(26), color: c.hint)),
            ]),
          ),
          if (master.verified) Icon(Icons.verified_rounded, color: c.accent, size: u(48), semanticLabel: s['rvVerified']),
        ]),
      ),
    );
  }
}

class _CompletionBlock extends StatelessWidget {
  const _CompletionBlock({required this.detail, required this.busy, required this.onWorkResult, required this.onDispute, required this.onEstimate, required this.onPay, required this.onDisputeThread});
  final OrderDetailData detail;
  final bool busy;
  final VoidCallback onWorkResult;
  final VoidCallback onDispute;
  final VoidCallback onEstimate;
  final VoidCallback onPay;
  final VoidCallback onDisputeThread;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final a = detail.actions;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(40), u(20), u(40), 0),
      child: Container(
        padding: EdgeInsets.all(u(28)),
        decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(u(36))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (a.estimatePending) Padding(padding: EdgeInsets.only(bottom: u(14)), child: GradientPill(key: const Key('history-estimate'), label: s['orHEstimate'], compact: true, onPressed: onEstimate)),
          if (detail.completionConfirmedAt != null) Text(s['orHConfirmed'], key: const Key('history-confirmed'), style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink)),
          if (detail.dispute != null) ...[
            if (detail.completionConfirmedAt != null || detail.actions.confirmCompletion || detail.actions.dispute || detail.actions.estimatePending) SizedBox(height: u(6)),
            Text(
              switch (detail.dispute!.status) {
                'resolved' => s['fbDisputeResolved'],
                'rejected' => s['fbDisputeRejected'],
                'cancelled' => s['fbDisputeCancelled'],
                _ => s['orHDisputeOpen'],
              },
              key: const Key('history-dispute-state'),
              style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink),
            ),
            SizedBox(height: u(14)),
            ZSoftButton(
              buttonKey: Key(detail.dispute!.status == 'open' ? 'history-dispute-open' : 'history-dispute-thread'),
              label: s['thOpenThread'],
              onPressed: onDisputeThread,
            ),
          ],
          if (a.confirmCompletion) ...[
            SizedBox(height: u(6)),
            ZSoftButton(buttonKey: const Key('history-work-result'), label: s['workResultTitle'], onPressed: busy ? null : onWorkResult),
          ],
          if (a.dispute) ...[SizedBox(height: u(14)), ZSoftButton(buttonKey: const Key('history-dispute'), label: s['orHDispute'], onPressed: onDispute)],
          if (detail.completionConfirmedAt != null && (detail.card.finalPrice ?? 0) > 0) ...[
            SizedBox(height: u(14)),
            GradientPill(key: const Key('history-pay'), label: s['orHPay'], compact: true, onPressed: onPay),
          ],
        ]),
      ),
    );
  }
}

/// The vertical history. Only events the server recorded are rows; while the order is active the latest one is the current step
/// (light-purple background). Nothing "upcoming" is invented.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.events, required this.current});
  final List<OrderEvent> events;
  final bool current;

  static const _known = {
    'create', 'confirm', 'decline', 'assign', 'accept', 'depart', 'arrive', 'start', 'complete', 'cancel', 'reschedule',
    'estimate_proposed', 'estimate_approved', 'estimate_rejected', 'estimate_withdrawn', 'completion_confirmed', 'dispute_opened',
    'dispute_resolved', 'dispute_rejected', 'review',
  };

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    // Newest first reads like the reference; the server sends oldest first.
    final rows = [for (final e in events) if (_known.contains(e.code)) e].reversed.toList();
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Container(
        key: const Key('history-timeline'),
        padding: EdgeInsets.symmetric(vertical: u(14)),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder)),
        child: Column(children: [
          for (var i = 0; i < rows.length; i++)
            _Row(
              event: rows[i],
              highlighted: current && i == 0,
              last: i == rows.length - 1,
              detail: _detail(s, rows[i]),
            ),
        ]),
      ),
    );
  }

  String? _detail(Strings s, OrderEvent e) {
    final d = e.detail;
    if (d == null || d.isEmpty) return null;
    return switch (e.code) {
      'reschedule' => () {
          final t = DateTime.tryParse(d.length >= 16 ? d.substring(0, 16) : d);
          return t == null ? null : s['orEvNewTime'].replaceAll('{t}', dateTimeText(s, t));
        }(),
      'assign' => s['orEvMaster'].replaceAll('{n}', d),
      'cancel' => s['orEvReason'].replaceAll('{r}', d),
      _ => null,
    };
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.event, required this.highlighted, required this.last, required this.detail});
  final OrderEvent event;
  final bool highlighted;
  final bool last;
  final String? detail;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final bad = event.code == 'cancel' || event.code == 'decline' || event.code == 'dispute_opened' || event.code == 'estimate_rejected';
    return Semantics(
      container: true,
      label: '${s['orEv_${event.code}']}, ${dateTimeText(s, event.at)}${detail == null ? '' : ', $detail'}${highlighted ? ', ${s['orHNow']}' : ''}',
      excludeSemantics: true,
      child: Container(
        key: highlighted ? const Key('timeline-current') : null,
        margin: EdgeInsets.symmetric(horizontal: u(14)),
        padding: EdgeInsets.symmetric(horizontal: u(18), vertical: u(16)),
        decoration: BoxDecoration(color: highlighted ? c.accentSoft : null, borderRadius: BorderRadius.circular(u(28))),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: u(50),
              child: Column(children: [
                Container(width: u(44), height: u(44), decoration: BoxDecoration(shape: BoxShape.circle, gradient: bad ? null : const LinearGradient(colors: ordersGradient), color: bad ? const Color(0xFFD93A3A) : null), child: Icon(bad ? Icons.close_rounded : Icons.check_rounded, color: Colors.white, size: u(30))),
                if (!last) Expanded(child: Container(width: u(4), color: c.dotIdle)),
              ]),
            ),
            SizedBox(width: u(20)),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : u(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['orEv_${event.code}'], style: zHomeText(size: u(32), weight: highlighted ? FontWeight.w800 : FontWeight.w700, color: c.ink, height: 1.2)),
                  if (detail != null) Text(detail!, style: zHomeText(size: u(26), color: c.hint, height: 1.3)),
                  Text(dateTimeText(s, event.at), style: zHomeText(size: u(24), color: c.hint)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Documents extends StatelessWidget {
  const _Documents({required this.docs, required this.onEstimate});
  final List<OrderDocument>? docs;
  final VoidCallback onEstimate;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    if (docs == null) return Padding(padding: EdgeInsets.all(u(30)), child: const Center(child: CircularProgressIndicator()));
    Widget row(String type, String title) {
      final doc = docs!.where((d) => d.type == type).firstOrNull;
      final ok = doc != null && doc.available;
      return Semantics(
        button: ok,
        label: ok ? '$title, ${s['orHDocOpen']}' : '$title, ${s['orHDocNotIssued']}',
        excludeSemantics: true,
        child: InkWell(
          key: Key('doc-$type'),
          borderRadius: BorderRadius.circular(u(28)),
          onTap: ok && type == 'estimate' ? onEstimate : null,
          child: Container(
            constraints: BoxConstraints(minHeight: u(120)),
            padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(16)),
            child: Row(children: [
              Icon(Icons.description_outlined, color: ok ? c.accent : c.hint, size: u(54)),
              SizedBox(width: u(24)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(title, style: zHomeText(size: u(32), weight: FontWeight.w700, color: c.ink)),
                  Text(ok ? (doc.total != null ? formatPrice(doc.total!) : s['orHDocOpen']) : s['orHDocNotIssued'], style: zHomeText(size: u(26), color: c.hint)),
                ]),
              ),
              if (ok && type == 'estimate') Icon(Icons.chevron_right_rounded, color: c.hint, size: u(48)),
            ]),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Container(
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder)),
        child: Column(children: [row('estimate', s['orHDocEstimate']), Divider(height: 1, color: c.cardBorder), row('completion_act', s['orHDocAct'])]),
      ),
    );
  }
}

class _ReviewSummary extends StatelessWidget {
  const _ReviewSummary({required this.review});
  final OrderReviewData review;
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final crit = [if (review.punctual) s['rvCritPunctual'], if (review.quality) s['rvCritQuality'], if (review.tidy) s['rvCritTidy']];
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: u(40)),
      child: Container(
        key: const Key('history-review'),
        padding: EdgeInsets.all(u(28)),
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(u(36)), border: Border.all(color: c.cardBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [for (var i = 1; i <= 5; i++) Icon(i <= review.rating ? Icons.star_rounded : Icons.star_outline_rounded, size: u(46), color: const Color(0xFFF5A623))]),
          SizedBox(height: u(8)),
          Text(review.published ? s['orReviewPublished'] : s['orReviewPending'], style: zHomeText(size: u(26), weight: FontWeight.w700, color: c.hint)),
          if (review.comment != null && review.comment!.isNotEmpty) Padding(padding: EdgeInsets.only(top: u(10)), child: Text(review.comment!, style: zHomeText(size: u(30), color: c.ink, height: 1.35))),
          if (crit.isNotEmpty) Padding(padding: EdgeInsets.only(top: u(10)), child: Text(s['rvCriteriaDone'].replaceAll('{c}', crit.join(', ')), style: zHomeText(size: u(26), color: c.hint, height: 1.3))),
        ]),
      ),
    );
  }
}
