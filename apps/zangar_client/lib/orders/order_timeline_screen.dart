import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/checkout_widgets.dart' show CheckoutAppBar;
import '../ui/strings.dart';
import 'order_documents.dart';
import 'order_photos.dart';
import 'orders_api.dart';
import 'orders_controller.dart';
import 'orders_models.dart';
import 'orders_widgets.dart';
import 'scope.dart';

/// "История заказа" (V3.1 `127:103985`): what happened and when, the photos by stage, the documents.
class OrderTimelineScreen extends StatefulWidget {
  const OrderTimelineScreen({super.key, required this.ctl, required this.opened, required this.onEstimate});

  /// The order screen's controller: the history stays live while it is open.
  final OrderDetailController ctl;
  final OrderDetailData opened;
  final Future<void> Function(OrderDetailData) onEstimate;

  @override
  State<OrderTimelineScreen> createState() => _OrderTimelineScreenState();
}

class _OrderTimelineScreenState extends State<OrderTimelineScreen> {
  List<OrderDocument>? _docs;
  bool _started = false;
  late int _events = widget.opened.events.length;

  OrderDetailData get _detail => widget.ctl.detail ?? widget.opened;
  String get _orderId => widget.opened.card.id;

  @override
  void initState() {
    super.initState();
    widget.ctl.addListener(_watchEvents);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_loadDocs());
  }

  @override
  void dispose() {
    widget.ctl.removeListener(_watchEvents);
    super.dispose();
  }

  void _watchEvents() { // a new server event may have issued a document
    final count = _detail.events.length;
    if (count != _events) unawaited(_loadDocs());
    _events = count;
  }

  Future<void> _estimate() async {
    await widget.onEstimate(_detail);
    if (mounted) unawaited(_loadDocs());
  }

  Future<void> _loadDocs() async {
    try {
      final api = OrdersScope.of(context).api;
      final lang = Strings.of(context).lang;
      var d = await api.orderDocuments(_orderId);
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
      final estimate = await api.estimateDocument(_orderId, lang: lang);
      sum = estimate.lines.where((l) => l.status == 'proposed').fold<int>(0, (a, l) => a + l.amount);
    } on Object {
      // The row stays without an amount.
    }
    return OrderDocument(type: doc.type, available: true, updatedAt: doc.updatedAt, total: sum == null || sum == 0 ? null : sum);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final api = OrdersScope.of(context).api;
    return Scaffold(
      key: const Key('order-timeline'),
      backgroundColor: ZV31.of(context).bg,
      body: Column(children: [
        CheckoutAppBar(title: s['orHTitle']),
        Expanded(
          child: ListenableBuilder(
            listenable: widget.ctl,
            builder: (context, _) {
              final d = _detail;
              return ListView(padding: const EdgeInsets.only(bottom: 20), children: [
                _Timeline(events: d.events, current: d.card.tab == OrdersTab.active),
                OrderSectionTitle(s['orHPhotos']),
                WorkPhotoGallery(orderId: d.card.id, photos: d.photos, api: api),
                OrderSectionTitle(s['orHDocs']),
                OrderDocumentList(docs: _docs, onEstimate: _estimate),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}

/// The newest recorded event and its time, for the row that opens the history.
String? lastEventLine(Strings s, List<OrderEvent> events) {
  final known = events.where((e) => _Timeline._known.contains(e.code)).toList();
  return known.isEmpty ? null : '${s['orEv_${known.last.code}']} · ${dateTimeText(s, known.last.at)}';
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
    return null;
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
