import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/models.dart';
import '../payments/payment_models.dart';
import '../payments/payments_api.dart';
import 'payment_sheets.dart';
import 'payment_widgets.dart';
import 'price_format.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// The payment of one order: amount and method as the server has them, confirm or reject the client's
/// report, manual returns and the operation history. Every change is re-read from the server.
class OrderPaymentSection extends StatefulWidget {
  const OrderPaymentSection({super.key, required this.api, required this.orderId, required this.orderNumber});
  final PaymentsApi api;
  final String orderId;
  final String orderNumber;

  @override
  State<OrderPaymentSection> createState() => _OrderPaymentSectionState();
}

class _OrderPaymentSectionState extends State<OrderPaymentSection> with LiveReload<OrderPaymentSection> {
  OrderPayment? _data;
  bool _failed = false;
  bool _forbidden = false;
  bool _busy = false;
  String? _message;

  /// Idempotency-Key of the last unconfirmed return submission: a retry of the same values reuses it.
  (ReturnChoice, String)? _pendingReturn;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.payment, RealtimeTopics.order};

  @override
  String get liveBookingId => widget.orderId;

  @override
  bool get liveBusy => _busy;

  @override
  Future<void> liveReload() async {
    final data = await widget.api.orderPayment(widget.orderId);
    if (!mounted) return;
    if (_busy) return liveMissed();
    setState(() { _data = data; _failed = false; });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final data = await widget.api.orderPayment(widget.orderId);
      if (mounted) setState(() => _data = data);
    } on OrdersApiException catch (e) {
      if (mounted) setState(() => e.status == 403 ? _forbidden = true : _failed = true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// One request at a time. On any failure the current server state is re-read before the next try.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    final s = Strings.of(context);
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } catch (e) {
      await _load();
      if (mounted) setState(() => _message = payErrorText(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm(OrderPayment data, int amount) async {
    final methods = [...data.methods];
    final chosen = data.payment?.method;
    if (chosen != null && !methods.contains(chosen)) methods.insert(0, chosen);
    final method = await showConfirmReceiptSheet(context, orderNumber: widget.orderNumber, amountTenge: amount, methods: methods, selected: chosen);
    if (method == null || !mounted) return;
    await _run(() async {
      final next = await widget.api.confirm(widget.orderId, amountTenge: amount, method: method);
      if (mounted) setState(() => _data = next);
    });
  }

  Future<void> _reject() async {
    final reason = await showRejectClaimSheet(context);
    if (reason == null || !mounted) return;
    await _run(() async {
      final next = await widget.api.reject(widget.orderId, reason);
      if (mounted) setState(() => _data = next);
    });
  }

  Future<void> _recordReturn(Payment payment, int max) async {
    final choice = await showRecordReturnSheet(context, maxTenge: max, methods: returnMethods);
    if (choice == null || !mounted) return;
    final pending = _pendingReturn;
    final key = pending != null && pending.$1 == choice ? pending.$2 : newIdempotencyKey();
    _pendingReturn = (choice, key);
    await _run(() async {
      await widget.api.recordReturn(payment.id, amountTenge: choice.amountTenge, reason: choice.reason, method: choice.method, idempotencyKey: key);
      _pendingReturn = null;
      await _load();
    });
  }

  Future<void> _sendReturn(PaymentReturn r) async {
    final method = await showSendReturnSheet(context, amountTenge: r.amountTenge, methods: returnMethods);
    if (method == null || !mounted) return;
    await _run(() async {
      await widget.api.sendReturn(r.id, method);
      await _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_forbidden) return const SizedBox.shrink();
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    final data = _data;
    final payment = data?.payment;
    final handles = PartnerAccessScope.of(context).canHandlePayments;
    return PayCard(
      key: const Key('order-payment'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.payments_outlined, color: payAccent(context)),
              const SizedBox(width: ZSpace.sm),
              Expanded(child: Text(s['payTitle'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
              IconButton(key: const Key('pay-refresh'), tooltip: s['payRefresh'], onPressed: _busy ? null : _load, color: payAccent(context), icon: const Icon(Icons.refresh)),
            ],
          ),
          if (_failed) ...[
            Text(s['payLoadFailed'], key: const Key('pay-load-failed'), style: t.bodyMedium?.copyWith(color: z.danger)),
            TextButton(key: const Key('pay-retry'), onPressed: _load, child: Text(s['retry'])),
          ],
          if (data == null && !_failed) const ZSkeleton(height: 96),
          if (data != null) ..._content(s, data, payment, handles),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: ZSpace.sm),
              child: Semantics(
                liveRegion: true,
                child: Text(_message!, key: const Key('pay-message'), style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600)),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _content(Strings s, OrderPayment data, Payment? payment, bool handles) {
    final t = Theme.of(context).textTheme;
    // The server's order-level amount wins: after a cancelled attempt it differs from that attempt's.
    final amount = data.amountTenge ?? payment?.amountTenge;
    final direct = payment?.isDirect ?? data.mode != 'online';
    // `canConfirm` is the server's decision (it also covers a cancelled or failed earlier attempt).
    // An unknown status is never confirmable.
    final open = const [null, 'created', 'processing', 'cancelled', 'failed'].contains(payment?.status);
    final canConfirm = handles && data.canConfirm && open && amount != null && (data.methods.isNotEmpty || payment?.method != null);
    final canReject = handles && data.canConfirm && (payment?.awaitingConfirmation ?? false);
    final returnable = handles ? data.returnableTenge : 0;
    final confirmedAt = payment?.confirmedAt;
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: PayPill(key: const Key('pay-status'), status: payment?.status, label: payStatusLabel(s, payment?.status)),
      ),
      const SizedBox(height: ZSpace.sm),
      if (data.discountTenge > 0) ...[
        PayRow(s['payPrice'], payAmountText(data.grossTenge)),
        PayRow(
          data.promoCode == null ? s['payDiscount'] : '${s['payDiscount']} ${data.promoCode}',
          '−${formatPrice(data.discountTenge)}',
          key: const Key('pay-discount'),
        ),
      ],
      PayRow(s['payAmount'], payAmountText(amount), strong: true),
      PayRow(s['payMethod'], payMethodLabel(s, payment?.method)),
      PayRow(s['payCommission'], direct ? s['payCommissionZero'] : payAmountText(payment?.commissionTenge)),
      if ((payment?.refundedTenge ?? 0) > 0) PayRow(s['payReturned'], formatPrice(payment!.refundedTenge)),
      if (payment?.claimedAt != null && !(payment!.received)) PayRow(s['payClaimedAt'], payMoment(s, payment.claimedAt!)),
      if (confirmedAt != null)
        PayRow(s[payment!.confirmedByRole == 'specialist' ? 'payConfirmedBySpecialist' : 'payConfirmedByBusiness'], payMoment(s, confirmedAt)),
      if (payment != null && !payment.received && payment.rejectionReason != null) PayRow(s['payRejectedReason'], payment.rejectionReason!),
      if (payment == null && !data.payable) PayNote(s['payNotYetPayable']),
      if (payment?.awaitingConfirmation ?? false) PayNote(s['payClaimedHint'], icon: Icons.notification_important_outlined),
      if (direct && (payment?.received ?? false)) ...[PayNote(s['payNotBank']), PayNote(s['payReceipt'], icon: Icons.receipt_long_outlined)],
      if (direct && !(payment?.received ?? false) && !(payment?.awaitingConfirmation ?? false)) PayNote(s['payDirectNote']),
      if (canConfirm) ...[
        const SizedBox(height: ZSpace.md),
        FilledButton(
          key: const Key('pay-confirm'),
          onPressed: _busy ? null : () => _confirm(data, amount),
          child: Text(_busy ? '…' : s['payConfirm'], textAlign: TextAlign.center),
        ),
      ],
      if (canReject) ...[
        const SizedBox(height: ZSpace.sm),
        OutlinedButton(key: const Key('pay-reject'), onPressed: _busy ? null : _reject, child: Text(s['payReject'])),
      ],
      if (data.returns.isNotEmpty) ...[
        const SizedBox(height: ZSpace.md),
        Text(s['payReturns'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        for (final r in data.returns) _return(s, r, handles),
      ],
      if (returnable > 0) ...[
        const SizedBox(height: ZSpace.md),
        OutlinedButton(
          key: const Key('pay-return-record'),
          onPressed: _busy ? null : () => _recordReturn(payment!, returnable),
          child: Text(s['payReturnRecord']),
        ),
      ],
      if (data.history.isNotEmpty)
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: const Key('pay-history'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            title: Text(s['payHistory'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
            children: [
              for (final h in data.history)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(payEventLabel(s, h.type)),
                  subtitle: Text(
                    [
                      if (h.at != null) payMoment(s, h.at!),
                      if (h.actorRole != null) _actor(s, h.actorRole!),
                      if (h.amountTenge != null) formatPrice(h.amountTenge!),
                      if (h.reason != null && h.reason!.isNotEmpty) h.reason!,
                    ].join(' · '),
                  ),
                ),
            ],
          ),
        ),
    ];
  }

  String _actor(Strings s, String role) => s[switch (role) {
    'consumer' => 'actorConsumer',
    'business' => 'actorBusiness',
    'pro' || 'specialist' => 'actorPro',
    'control' => 'actorControl',
    _ => 'actorSystem',
  }];

  Widget _return(Strings s, PaymentReturn r, bool handles) {
    final t = Theme.of(context).textTheme;
    return Padding(
      key: Key('pay-return-${r.id}'),
      padding: const EdgeInsets.only(top: ZSpace.sm),
      child: Container(
        padding: const EdgeInsets.all(ZSpace.sm),
        decoration: BoxDecoration(color: payTint(context).withValues(alpha: 0.5), borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: ZSpace.sm,
              runSpacing: ZSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(formatPrice(r.amountTenge), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                PayPill(status: r.state, label: payReturnStateLabel(s, r.state)),
              ],
            ),
            if (r.reason != null && r.reason!.isNotEmpty) Text(r.reason!, style: t.bodyMedium),
            if (r.closeNote != null && r.closeNote!.isNotEmpty) Text(r.closeNote!, style: t.bodySmall),
            if (handles && r.awaitsSending)
              Padding(
                padding: const EdgeInsets.only(top: ZSpace.sm),
                child: FilledButton(key: Key('pay-return-send-${r.id}'), onPressed: _busy ? null : () => _sendReturn(r), child: Text(s['payReturnSend'])),
              ),
          ],
        ),
      ),
    );
  }
}
