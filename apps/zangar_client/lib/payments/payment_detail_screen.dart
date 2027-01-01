import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/booking_transport.dart' show BookingApiException;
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
        final u = context.hpx;
        return RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
            children: _content(context, d),
          ),
        );
      },
    ));
  }

  List<Widget> _content(BuildContext context, PaymentDetail d) {
    final s = Strings.of(context);
    final u = context.hpx;
    final p = d.payment;
    final refunded = paymentRefundedLine(s, p);
    final gap = SizedBox(height: u(28));
    return [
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
      PaymentCard(
        key: const Key('payment-summary'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PaymentText(s['payForOrder'].replaceFirst('{n}', p.orderNumber), size: 32, weight: FontWeight.w800),
          if (p.partnerName != null) PaymentText(s['dpPartner'].replaceFirst('{name}', p.partnerName!), size: 27, hint: true),
          SizedBox(height: u(12)),
          PaymentText(paymentStatusLabel(s, p), key: const Key('payment-status'), size: 30, weight: FontWeight.w800, color: ZV31.of(context).primary),
          SizedBox(height: u(12)),
          if (p.discountTenge > 0) ...[
            PaymentRow(s['payServiceCost'], formatPrice(p.amountTenge + p.discountTenge)),
            PaymentRow(s['prDiscount'], '−${formatPrice(p.discountTenge)}', key: const Key('payment-discount')),
          ],
          PaymentRow(s['payTotal'], formatPrice(p.amountTenge), strong: true),
          if (p.direct) PaymentRow(s['dpCommission'], formatPrice(p.commissionTenge)),
          if (p.method != null) PaymentRow(s['dpMethodRow'], paymentMethodLabel(s, p.method!)),
          if (p.claimedAt != null) PaymentRow(s['dpClaimedAt'], paymentWhen(s, p.claimedAt!)),
          if (p.confirmedAt != null) PaymentRow(s['dpConfirmedAt'], paymentWhen(s, p.confirmedAt!)),
          if (refunded != null) PaymentText(refunded, size: 28, weight: FontWeight.w700),
          if (p.direct && p.paid) PaymentText(s['dpNotBank'], size: 26, hint: true),
        ]),
      ),
      if (widget.payScreen != null && (p.status == 'created' || p.status == 'processing')) ...[
        gap,
        GradientPill(
          key: const Key('payment-open'),
          label: s['dpGoPay'],
          compact: true,
          onPressed: () => _open(widget.payScreen!(p)),
        ),
      ],
      if (d.returns.isNotEmpty) ...[
        gap,
        PaymentText(s['dpReturnsTitle'], size: 34, weight: FontWeight.w800),
        for (final r in d.returns) ...[
          SizedBox(height: u(16)),
          PaymentReturnCard(item: r, busy: _busy, onReceived: () => _confirmReturn(r), onNotReceived: () => _rejectReturn(r)),
        ],
      ],
      if (_errorKey != null) ...[
        SizedBox(height: u(20)),
        Semantics(liveRegion: true, child: PaymentText(s[_errorKey!], key: const Key('payment-detail-error'), size: 27, color: ZV31.of(context).dangerFg)),
      ],
      if (d.history.isNotEmpty) ...[gap, PaymentText(s['dpHistoryTitle'], size: 34, weight: FontWeight.w800), SizedBox(height: u(16)), PaymentTimeline(entries: d.history)],
      if (p.direct) ...[gap, PaymentCard(tinted: true, child: PaymentText(s['dpReceiptNote'], size: 27))],
      SizedBox(height: u(16)),
      PaymentLink(key: const Key('pay-dispute'), label: s['dpDispute'], onTap: () => _dispute(p.orderId)),
    ];
  }
}
