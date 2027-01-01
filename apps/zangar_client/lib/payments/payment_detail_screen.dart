import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/booking_transport.dart' show BookingApiException;
import '../orders/order_parts.dart';
import '../orders/orders_widgets.dart' show GradientPill;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'payment_returns.dart';
import 'payment_widgets.dart';
import 'payments_api.dart';

/// One payment: what was agreed, its manual returns and the server's operation history.
class PaymentDetailScreen extends StatefulWidget {
  const PaymentDetailScreen({super.key, required this.api, required this.intentId, this.payScreen});
  final PaymentsApi api;
  final String intentId;

  /// Builds the payment screen for an unfinished payment. Supplied by callers outside the payment screens (which
  /// this file cannot import back); opened from a payment screen, "back" already leads there.
  final Widget Function(PaymentIntent payment)? payScreen;

  @override
  State<PaymentDetailScreen> createState() => _PaymentDetailScreenState();
}

class _PaymentDetailScreenState extends State<PaymentDetailScreen> {
  PaymentDetail? _detail;
  bool _failed = false;
  bool _busy = false;
  String? _errorKey;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final seq = ++_seq;
    try {
      final d = await widget.api.paymentDetail(widget.intentId);
      if (mounted && seq == _seq) setState(() => _detail = d);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _act(Future<PaymentDetail> Function() call) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      final d = await call();
      _seq++; // a re-read started before this answer is stale
      if (mounted) setState(() => _detail = d);
    } on Object catch (e) {
      await _load();
      if (mounted) setState(() => _errorKey = e is BookingApiException && e.status == 409 ? 'dpStateChanged' : 'dpActionError');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmReturn(PaymentReturn r) async {
    if (await askReturnReceived(context, r) && mounted) await _act(() => widget.api.confirmReturn(widget.intentId, r.id));
  }

  Future<void> _rejectReturn(PaymentReturn r) async {
    final reason = await askReturnProblem(context);
    if (reason != null && mounted) await _act(() => widget.api.rejectReturn(widget.intentId, r.id, reason));
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await _load();
  }

  Future<void> _dispute(String orderId) async {
    await openPaymentDispute(context, orderId);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RealtimeRefresh(topics: const {RealtimeTopics.payment}, bookingId: _detail?.payment.orderId, onRefresh: () async {
      if (!_busy) await _load();
    }, child: PaymentPage(
      title: s['dpDetails'],
      body: (context) {
        final d = _detail;
        if (d == null) {
          return _failed
              ? PaymentLoadFailed(retryKey: const Key('payment-detail-retry'), onRetry: _load)
              : const Center(child: CircularProgressIndicator(key: Key('payment-detail-loading')));
        }
        final dock = _dock(context, d);
        return Column(children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: _content(context, d),
              ),
            ),
          ),
          if (dock.isNotEmpty) OrderDock(children: dock),
        ]);
      },
    ));
  }

  /// The return the business says it sent and the client has not answered: the screen is about it (V3.1 127:103971).
  static PaymentReturn? _asked(PaymentDetail d) => d.returns.where((r) => r.state == 'sent').firstOrNull;

  bool _unfinished(PaymentIntent p) => widget.payScreen != null && (p.status == 'created' || p.status == 'processing');

  /// The answer to a return, or the way to finish the payment with the problem link under it (V3.1 127:103956).
  List<Widget> _dock(BuildContext context, PaymentDetail d) {
    final s = Strings.of(context);
    final p = d.payment;
    final asked = _asked(d);
    if (asked != null) {
      return [
        GradientPill(key: ValueKey('return-confirm-${asked.id}'), label: s['dpReturnReceived'], onPressed: _busy ? null : () => _confirmReturn(asked)),
        PaymentLink(key: ValueKey('return-reject-${asked.id}'), label: s['dpReturnNotReceived'], onTap: _busy ? null : () => _rejectReturn(asked)),
      ];
    }
    if (!_unfinished(p)) return const [];
    return [
      GradientPill(key: const Key('payment-open'), label: s['dpGoPay'], onPressed: () => _open(widget.payScreen!(p))),
      _disputeLink(s, p.orderId),
    ];
  }

  Widget _disputeLink(Strings s, String orderId) => PaymentLink(key: const Key('pay-dispute'), label: s['dpDispute'], onTap: () => _dispute(orderId));

  List<Widget> _content(BuildContext context, PaymentDetail d) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final p = d.payment;
    final asked = _asked(d);
    final others = [for (final r in d.returns) if (r.id != asked?.id) r];
    const gap = SizedBox(height: 12);
    return [
      if (asked != null) ...[
        Align(alignment: Alignment.centerLeft, child: ZV31StatusTag(s['dpOpenReturn'], tone: ZV31Tone.info, showIcon: false)),
        const SizedBox(height: 10),
        Semantics(header: true, child: Text(s['dpCheckReturn'], style: ZV31Text.headline.copyWith(color: z.ink))),
        gap,
        _returnSummary(s, p, asked),
        gap,
        Text(s['dpReturnAsk'].replaceFirst('{amount}', formatPrice(asked.amountTenge)), style: ZV31Text.body.copyWith(color: z.inkMuted)),
        const SizedBox(height: 6),
        if (asked.reason.isNotEmpty) Text(asked.reason, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ] else ...[
        // V3.1 127:103956: why the business did not confirm stands above the payment.
        if (p.rejectionReason case final reason?) ...[
          ZV31Banner(
            key: const Key('payment-rejected-reason'),
            tone: ZV31Tone.danger,
            title: p.status == 'created' ? s['dpRejectedTitle'] : null,
            text: s['dpRejectedBody'].replaceFirst('{r}', reason),
          ),
          gap,
        ],
        _summary(context, p),
      ],
      if (others.isNotEmpty) ...[
        OrderHeading(s['dpReturnsTitle']),
        for (final r in others) ...[
          PaymentReturnCard(item: r, busy: _busy, onReceived: () => _confirmReturn(r), onNotReceived: () => _rejectReturn(r)),
          gap,
        ],
      ],
      if (_errorKey != null) ...[
        gap,
        Semantics(liveRegion: true, child: PaymentText(s[_errorKey!], key: const Key('payment-detail-error'), size: 27, color: z.dangerFg)),
      ],
      if (d.history.isNotEmpty) ...[OrderHeading(s['dpHistoryTitle']), PaymentTimeline(entries: d.history, lastIsCurrent: !p.paid)],
      if (p.direct) ...[gap, Text(s['dpReceiptNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted))],
      if (asked != null || !_unfinished(p)) ...[const SizedBox(height: 8), _disputeLink(s, p.orderId)],
    ];
  }

  Widget _returnSummary(Strings s, PaymentIntent p, PaymentReturn asked) => PaymentCard(
        key: const Key('payment-summary'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
          PaymentRow(s['dpOrderRow'], '№${p.orderNumber}'),
          PaymentRow(s['dpPaidRow'], formatPrice(p.amountTenge)),
          PaymentRow(s['dpReturnRow'], formatPrice(asked.amountTenge), strong: true),
        ]),
      );

  Widget _summary(BuildContext context, PaymentIntent p) {
    final s = Strings.of(context);
    final refunded = paymentRefundedLine(s, p);
    return PaymentCard(
      key: const Key('payment-summary'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
        Align(
          alignment: Alignment.centerLeft,
          child: ZV31StatusTag(paymentStatusLabel(s, p), key: const Key('payment-status'), tone: p.paid ? ZV31Tone.success : ZV31Tone.neutral, showIcon: false),
        ),
        PaymentRow(s['dpOrderRow'], '№${p.orderNumber}'),
        if (p.partnerName != null) PaymentRow(s['dpPayee'], p.partnerName!),
        if (p.method != null) PaymentRow(s['dpMethodRow'], paymentMethodLabel(s, p.method!)),
        if (p.claimedAt != null) PaymentRow(s['dpClaimedAt'], paymentWhen(s, p.claimedAt!)),
        if (p.confirmedAt != null) PaymentRow(s['dpConfirmedAt'], paymentWhen(s, p.confirmedAt!)),
        if (p.discountTenge > 0) ...[
          PaymentRow(s['payServiceCost'], formatPrice(p.amountTenge + p.discountTenge)),
          PaymentRow(s['prDiscount'], '−${formatPrice(p.discountTenge)}', key: const Key('payment-discount')),
        ],
        if (p.direct) PaymentRow(s['dpCommission'], formatPrice(p.commissionTenge)),
        PaymentRow(s['payTotal'], formatPrice(p.amountTenge), strong: true),
        if (refunded != null) PaymentText(refunded, size: 28, weight: FontWeight.w700),
        if (p.direct && p.paid) PaymentText(s['dpNotBank'], size: 26, hint: true),
      ]),
    );
  }
}
