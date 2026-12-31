import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'payment_confirm_screen.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// Payment block of a completed job (ADR 019). Shows the server's amount, method and status; offers
/// the confirmation only when the server says this specialist may give it. No platform commission or
/// partner economics here. No owner reference shows this block: it follows the cards of ref 54/55.
class JobPaymentCard extends StatefulWidget {
  const JobPaymentCard({super.key, required this.api, required this.job, this.onLoaded});
  final JobsApi api;
  final Job job;
  final ValueChanged<OrderPayment>? onLoaded;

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
    return ZCard(
      key: const Key('job-payment'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(s['payTitle'], style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
          const SizedBox(height: ZSpace.sm),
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
      ),
    );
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
    return [
      Wrap(
        spacing: ZSpace.md,
        runSpacing: 4,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(s['payAmount'], style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          Text(
            ProKit.money(amount),
            key: const Key('payment-amount'),
            style: TextStyle(fontFamily: zV31FontFamily, fontSize: 22, fontWeight: FontWeight.w800, color: z.primary),
          ),
        ],
      ),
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
      const SizedBox(height: ZSpace.sm),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: ZStatusBadge(key: const Key('payment-status'), kind: kind, label: title),
      ),
      if (body != null) ...[const SizedBox(height: 6), Text(body, style: t.bodyMedium?.copyWith(color: z.ink))],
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
        Text(
          partner == null ? s['payWhoConfirms'] : s['payWhoConfirmsNamed'].replaceAll('{partner}', partner),
          key: const Key('payment-who-confirms'),
          style: muted,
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
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            backgroundColor: ProKit.ctaOf(context),
            foregroundColor: ProKit.onCtaOf(context),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(s['payConfirmAction'], textAlign: TextAlign.center),
        ),
      ],
      if (waiting) _refresh(s),
    ];
  }

  Widget _refresh(Strings s) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton.icon(
      key: const Key('payment-refresh'),
      onPressed: _loading ? null : _load,
      icon: const Icon(Icons.refresh, size: 20),
      label: Text(s['payRefresh']),
    ),
  );

  (ZStatusKind, String, String?) _state(Strings s, OrderPayment data) {
    final payment = data.payment;
    final (ZStatusKind, String, String?) awaitingClient = data.payable
        ? (
            ZStatusKind.pending,
            s['payAwaitClientTitle'],
            payment?.rejectionReason == null
                ? s['payAwaitClientBody']
                : s['payRejectedBody'].replaceAll('{reason}', payment!.rejectionReason!),
          )
        : (ZStatusKind.pending, s['payAwaitCompletionTitle'], s['payAwaitCompletionBody']);
    final online = data.direct ? null : s['payOnlineBody'];
    return switch (payment?.status) {
      null || PaymentStatus.created => data.direct ? awaitingClient : (ZStatusKind.pending, s['payAwaitClientTitle'], online),
      PaymentStatus.processing => (ZStatusKind.pending, s['payAwaitConfirmTitle'], online ?? s['payAwaitConfirmBody']),
      PaymentStatus.succeeded => (
        ZStatusKind.success,
        s['payConfirmedTitle'],
        online ?? _confirmedBy(s, payment!),
      ),
      PaymentStatus.refunded => (ZStatusKind.neutral, s['payRefundedTitle'], online),
      PaymentStatus.partiallyRefunded => (ZStatusKind.neutral, s['payPartlyRefundedTitle'], online),
      PaymentStatus.failed || PaymentStatus.cancelled =>
        data.payable ? awaitingClient : (ZStatusKind.neutral, s['payClosedTitle'], online),
      PaymentStatus.unknown => (ZStatusKind.neutral, s['payUnknownTitle'], online),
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
