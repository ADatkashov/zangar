import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'estimate_parts.dart';
import 'payment_confirm_screen.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// Payment block of a completed job (ADR 019), V3.1 «Оплата заказа». Shows the server's amount, method and status; offers
/// the confirmation only when the server says this specialist may give it. No platform commission or
/// partner economics here. [flat] is the
/// block as its own screen (no card around it, the order named under the amount).
class JobPaymentCard extends StatefulWidget {
  const JobPaymentCard({super.key, required this.api, required this.job, this.onLoaded, this.flat = false});
  final JobsApi api;
  final Job job;
  final ValueChanged<OrderPayment>? onLoaded;
  final bool flat;

  @override
  State<JobPaymentCard> createState() => _JobPaymentCardState();
}

class _JobPaymentCardState extends State<JobPaymentCard> {
  OrderPayment? _data;
  Object? _error;
  bool _loading = true;
  String? _notice; // strings key: why the last confirmation did not go through

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await jobPaymentsOf(widget.api)!.payment(widget.job.id);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
      widget.onLoaded?.call(data);
    } catch (e) {
      if (!mounted) return;
      // A stale status must not keep offering the action: drop it.
      setState(() {
        _data = null;
        _error = e;
        _loading = false;
      });
    }
  }

  /// Silent: the block stays as it is unless the server answers.
  Future<void> _refreshSilently() async {
    if (_loading) return;
    final data = await jobPaymentsOf(widget.api)!.payment(widget.job.id);
    if (!mounted || _loading) return;
    setState(() {
      _data = data;
      _error = null;
    });
    widget.onLoaded?.call(data);
  }

  Future<void> _confirm(OrderPayment data) async {
    setState(() => _notice = null);
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(
        builder: (_) => PaymentConfirmScreen(api: widget.api, job: widget.job, data: data),
      ),
    );
    if (!mounted || result == null) return;
    if (result is OrderPayment) {
      setState(() => _data = result);
      widget.onLoaded?.call(result);
      return;
    }
    final e = result is JobsApiException ? result : null;
    setState(() => _notice = switch (e) {
      JobsApiException(notCollector: true) => 'payNotCollector',
      JobsApiException(selfConfirmation: true) => 'paySelfConfirmation',
      JobsApiException(paymentAmountMismatch: true) => 'payAmountChanged',
      JobsApiException(methodUnavailable: true) => 'payMethodGone',
      JobsApiException(invalidState: true) => 'payStateChanged',
      JobsApiException(offline: true) => 'payConfirmOffline',
      _ => 'payConfirmFailed',
    });
    // Whatever happened, the server holds the truth (the request may even have reached it).
    await _load();
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: const {RealtimeTopics.payment, RealtimeTopics.order},
    bookingId: widget.job.id,
    onRefresh: _refreshSilently,
    child: _card(context),
  );

  Widget _card(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final data = _data;
    final block = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.flat) ...[
            Semantics(header: true, child: Text(s['payTitle'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            const SizedBox(height: ZSpace.sm),
          ],
          if (_notice != null) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                s[_notice!],
                key: const Key('payment-notice'),
                style: t.bodyMedium?.copyWith(color: z.danger, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: ZSpace.sm),
          ],
          if (_loading && data == null) ...[
            const ZSkeleton(key: Key('payment-loading'), height: 24),
            const SizedBox(height: ZSpace.sm),
            const ZSkeleton(height: 48),
          ] else if (_error != null) ...[
            Text(
              s[_error is JobsApiException && (_error! as JobsApiException).offline ? 'offlineTitle' : 'payLoadFailed'],
              key: const Key('payment-error'),
              style: t.bodyMedium?.copyWith(color: z.ink),
            ),
            const SizedBox(height: ZSpace.sm),
            OutlinedButton(key: const Key('payment-retry'), onPressed: _load, child: Text(s['retry'])),
          ] else if (data != null)
            ..._content(context, s, data),
        ],
      );
    const key = Key('job-payment');
    return widget.flat ? KeyedSubtree(key: key, child: block) : ZCard(key: key, child: block);
  }

  List<Widget> _content(BuildContext context, Strings s, OrderPayment data) {
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final payment = data.payment;
    final amount = data.amountTenge ?? payment?.amountTenge;
    if (amount == null) {
      return [
        Text(s['payNoAmountTitle'], key: const Key('payment-no-amount'), style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(s['payNoAmountBody'], style: t.bodyMedium?.copyWith(color: z.muted)),
        _refresh(s),
      ];
    }
    final (kind, title, body) = _state(s, data);
    final method = payment?.method;
    final muted = t.bodyMedium?.copyWith(color: z.muted);
    final waiting = !data.paid;
    final partner = payment?.partnerName;
    final number = widget.job.orderNumber;
    final service = widget.job.serviceTitle;
    return [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: ZV31StatusTag(key: const Key('payment-status'), title, tone: kind),
      ),
      const SizedBox(height: 10),
      BigAmount(ProKit.money(amount), key: const Key('payment-amount'), size: widget.flat ? 36 : 28),
      if (widget.flat)
        Text(number == null ? service : '${s['orderNumberTitle'].replaceAll('{n}', number)} · $service', style: muted),
      if (data.discountTenge > 0) ...[
        const SizedBox(height: 4),
        Text(
          '${s['payDiscount']}${data.promoCode == null ? '' : ' ${data.promoCode}'}: −${ProKit.money(data.discountTenge)}',
          key: const Key('payment-discount'),
          style: muted,
        ),
      ],
      if (data.direct) ...[
        const SizedBox(height: ZSpace.sm),
        Text(s['payMethod'], style: muted),
        Text(
          method == null ? s['payMethodNone'] : s['payMethod_${method.wire}'],
          key: const Key('payment-method'),
          style: t.bodyLarge?.copyWith(color: z.ink, fontWeight: FontWeight.w600),
        ),
      ],
      if (body != null) ...[const SizedBox(height: ZSpace.sm), ZNotice(body: body)],
      if (payment != null && payment.refundedTenge > 0) ...[
        const SizedBox(height: 6),
        Text('${s['payRefundedAmount']}: ${ProKit.money(payment.refundedTenge)}', key: const Key('payment-refunded'), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
      ],
      if (payment != null && payment.openReturns > 0) ...[
        const SizedBox(height: 6),
        Text(s['payReturnOpen'], key: const Key('payment-return-open'), style: t.bodyMedium?.copyWith(color: z.ink)),
      ],
      if (data.direct && waiting && !data.canConfirm) ...[
        const SizedBox(height: ZSpace.sm),
        ZNotice(
          key: const Key('payment-who-confirms'),
          tone: ZV31Tone.info,
          body: partner == null ? s['payWhoConfirms'] : s['payWhoConfirmsNamed'].replaceAll('{partner}', partner),
        ),
      ],
      if (data.direct) ...[
        const SizedBox(height: ZSpace.sm),
        Text('${s['payNotBank']} ${s['payReceipt']}', style: t.bodySmall?.copyWith(color: z.muted)),
      ],
      if (data.confirmable) ...[
        const SizedBox(height: ZSpace.md),
        FilledButton(
          key: const Key('payment-confirm-open'),
          onPressed: _loading ? null : () => _confirm(data),
          child: Text(s['payGetTitle'], textAlign: TextAlign.center),
        ),
      ],
      if (waiting) _refresh(s),
    ];
  }

  Widget _refresh(Strings s) => Padding(
    padding: const EdgeInsets.only(top: ZSpace.sm),
    child: OutlinedButton(
      key: const Key('payment-refresh'),
      onPressed: _loading ? null : _load,
      child: Text(s['payRefresh'], textAlign: TextAlign.center),
    ),
  );

  (ZV31Tone, String, String?) _state(Strings s, OrderPayment data) {
    final payment = data.payment;
    final (ZV31Tone, String, String?) awaitingClient = data.payable
        ? (
            ZV31Tone.warning,
            s['payAwaitClientTitle'],
            payment?.rejectionReason == null
                ? s['payAwaitClientBody']
                : s['payRejectedBody'].replaceAll('{reason}', payment!.rejectionReason!),
          )
        : (ZV31Tone.warning, s['payAwaitCompletionTitle'], s['payAwaitCompletionBody']);
    final online = data.direct ? null : s['payOnlineBody'];
    return switch (payment?.status) {
      null || PaymentStatus.created => data.direct ? awaitingClient : (ZV31Tone.warning, s['payAwaitClientTitle'], online),
      PaymentStatus.processing => (ZV31Tone.warning, s['payAwaitConfirmTitle'], online ?? s['payAwaitConfirmBody']),
      PaymentStatus.succeeded => (
        ZV31Tone.success,
        s['payConfirmedTitle'],
        online ?? _confirmedBy(s, payment!),
      ),
      PaymentStatus.refunded => (ZV31Tone.neutral, s['payRefundedTitle'], online),
      PaymentStatus.partiallyRefunded => (ZV31Tone.neutral, s['payPartlyRefundedTitle'], online),
      PaymentStatus.failed || PaymentStatus.cancelled =>
        data.payable ? awaitingClient : (ZV31Tone.neutral, s['payClosedTitle'], online),
      PaymentStatus.unknown => (ZV31Tone.neutral, s['payUnknownTitle'], online),
    };
  }

  /// «Confirmed by the business · 14 Dec, 16:05» in the job's (Almaty, UTC+5) wall clock.
  String? _confirmedBy(Strings s, Payment p) {
    final who = switch (p.confirmedByRole) {
      'business' => s['payConfirmedByBusiness'],
      'specialist' => s['payConfirmedBySpecialist'],
      _ => null,
    };
    if (who == null) return null;
    final at = p.confirmedAt;
    return at == null ? who : '$who · ${formatWhen(s.lang, at)}';
  }
}
