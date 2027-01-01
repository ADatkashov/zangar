import 'dart:math';

import 'package:material_ui/material_ui.dart';
import '../marketing/growth_api.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../booking/booking_transport.dart' show BookingApiException;
import '../orders/orders_widgets.dart' show GradientPill;
import '../orders/order_parts.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'direct_payment_status.dart';
import 'payment_detail_screen.dart';
import 'payment_history_screen.dart';
import 'payment_kinds.dart';
import 'payment_widgets.dart';
import 'payments_api.dart';
import 'promo_code_card.dart';

/// Direct Payment Mode (reference 09 adapted): the client pays the business partner outside ZANGAR,
/// reports it, and the order counts as paid only after the business confirms. Amounts are the server's.
class DirectPaymentScreen extends StatefulWidget {
  const DirectPaymentScreen({
    super.key,
    required this.api,
    required this.orderId,
    required this.orderNumber,
    required this.amountTenge,
    this.serviceTitle,
    this.serviceCategory,
    this.slotLabel,
    this.streetLabel,
    this.imageUrl,
  });

  final PaymentsApi api;
  final String orderId;
  final String orderNumber;
  final int amountTenge;
  final String? serviceTitle;
  final String? serviceCategory;
  final String? slotLabel;
  final String? streetLabel;
  final String? imageUrl;

  @override
  State<DirectPaymentScreen> createState() => _DirectPaymentScreenState();
}

class _DirectPaymentScreenState extends State<DirectPaymentScreen> {
  PaymentOptions? _options;
  PaymentIntent? _payment;
  String? _selected;
  bool _loading = true;
  bool _busy = false;
  String? _errorKey;
  int _seq = 0;

  /// Idempotency keys of attempts that have not succeeded yet, by method.
  final Map<String, String> _keys = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _newKey() => 'pay-${widget.orderId}-${DateTime.now().millisecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';

  /// The payment that is still in play; a cancelled or failed one is history.
  PaymentIntent? get _live {
    final p = _payment;
    return p == null || p.status == 'cancelled' || p.status == 'failed' ? null : p;
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final seq = ++_seq;
    try {
      final options = await widget.api.paymentOptions(widget.orderId);
      final payment = await widget.api.orderPayment(widget.orderId);
      if (!mounted || seq != _seq) return;
      setState(() {
        _options = options;
        _payment = payment;
        final kinds = [for (final m in options.methods) m.kind];
        if (!kinds.contains(_selected)) {
          _selected = kinds.contains(payment?.method) ? payment!.method : kinds.firstOrNull;
        }
        _loading = false;
      });
    } on Object {
      if (mounted && seq == _seq) setState(() => _loading = false);
    }
  }

  Future<void> _act(Future<PaymentIntent> Function() call) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _errorKey = null;
    });
    try {
      final p = await call();
      if (!mounted) return;
      if (p.orderId != widget.orderId || p.currency != 'KZT' || p.amountTenge <= 0) {
        setState(() => _errorKey = 'dpActionError');
        return;
      }
      _keys.clear();
      _seq++; // a re-read started before this answer is stale
      setState(() => _payment = p);
    } on Object catch (e) {
      // The request may have reached the server: show what it holds now.
      await _load(silent: true);
      if (!mounted) return;
      final api = e is BookingApiException ? e : null;
      setState(() => _errorKey = api?.code == 'payment_method_unavailable'
          ? 'dpMethodUnavailable'
          : api?.status == 409
              ? 'dpStateChanged'
              : 'dpActionError');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  final _reportedKinds = <String>{};

  void _choose(String kind) {
    final growth = signedInGrowthOf(context);
    _act(() async {
      final p = await widget.api.chooseMethod(widget.orderId, kind, _keys.putIfAbsent(kind, _newKey));
      if (_reportedKinds.add(kind)) {
        reportMarketingEvent(growth, 'payment_method_selected',
            dedupeKey: marketingEventKey('pm'), props: {'method': paymentKinds.contains(kind) ? kind : 'other'});
      }
      return p;
    });
  }

  Future<void> _claim(PaymentIntent p) async {
    final s = Strings.of(context);
    final amount = formatPrice(p.amountTenge);
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(s['dpClaimTitle']),
        content: Text(s['dpClaimBody'].replaceFirst('{amount}', amount)),
        actions: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FilledButton(key: const Key('pay-claim-yes'), onPressed: () => Navigator.of(dialog).pop(true), child: Text(s['dpYes'])),
            TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: Text(s['dpBack'])),
          ]),
        ],
      ),
    );
    if (yes == true && mounted) await _act(() => widget.api.claim(p.id));
  }

  /// The server cancels an open payment when the discount changes, so a new one needs a new key.
  Future<void> _promoChanged() async {
    _keys.clear();
    await _load(silent: true);
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await _load(silent: true);
  }

  Future<void> _dispute() async {
    await openPaymentDispute(context, widget.orderId);
    if (mounted) await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RealtimeRefresh(topics: const {RealtimeTopics.payment, RealtimeTopics.order}, bookingId: widget.orderId, onRefresh: () async {
      if (!_busy && !_loading) await _load(silent: true);
    }, child: PaymentPage(
      title: s['payTitle'],
      body: (context) {
        if (_loading) return const Center(child: CircularProgressIndicator(key: Key('pay-loading')));
        if (_options == null) return PaymentLoadFailed(retryKey: const Key('pay-retry-load'), onRetry: _load);
        final dock = _dock(context);
        return Column(children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _load(silent: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: _content(context),
              ),
            ),
          ),
          if (dock.isNotEmpty) OrderDock(children: dock),
        ]);
      },
    ));
  }

  /// The next step of an unpaid order; empty while nothing can be chosen.
  List<Widget> _dock(BuildContext context) {
    final s = Strings.of(context);
    final live = _live;
    final options = _options!;
    if (live != null && (live.status == 'processing' || live.paid)) return const [];
    if (live == null && !options.payable) return const [];
    final option = options.methods.where((m) => m.kind == _selected).firstOrNull;
    final chosen = live != null && live.method != null && live.method == _selected;
    return [
      if (chosen)
        GradientPill(
          key: const Key('pay-claim'),
          label: s['dpClaim'].replaceFirst('{amount}', formatPrice(live.amountTenge)),
          busy: _busy,
          onPressed: _busy ? null : () => _claim(live),
        )
      else
        GradientPill(
          key: const Key('pay-choose'),
          label: s['dpSelect'],
          busy: _busy,
          onPressed: _busy || option == null ? null : () => _choose(option.kind),
        ),
      if (live != null) PaymentLink(key: const Key('pay-cancel'), label: s['dpCancelPayment'], onTap: _busy ? null : () => _act(() => widget.api.cancel(live.id))),
    ];
  }

  /// A method is chosen and the money is not reported yet: the screen is about paying it (V3.1 127:103934).
  bool get _paying {
    final live = _live;
    return live != null && live.status != 'processing' && !live.paid && live.method != null && live.method == _selected;
  }

  List<Widget> _content(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final options = _options!;
    final live = _live;
    final amount = live?.amountTenge ?? options.amountTenge ?? widget.amountTenge;
    final partner = live?.partnerName ?? options.partnerName;
    final discount = live?.discountTenge ?? options.discountTenge;
    final paying = _paying;
    final Object api = widget.api;
    const gap = SizedBox(height: 12);
    return [
      // The frame draws who is paid, our commission and the sum; the choosing step only.
      if (!paying) ...[
        PaymentCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
            if (partner != null) PaymentRow(s['dpPayee'], partner),
            if (discount > 0) ...[
              PaymentRow(s['payServiceCost'], formatPrice(amount + discount)),
              PaymentRow(s['prDiscount'], '−${formatPrice(discount)}', key: const Key('pay-discount')),
            ],
            PaymentRow(s['dpCommission'], formatPrice(live?.commissionTenge ?? 0)),
            PaymentRow(s['payTotal'], formatPrice(amount), strong: true),
          ]),
        ),
        gap,
      ],
      // A payment that is moving or has moved keeps its amount; only an unpaid one can take a code.
      if (api is PromoApi && (live == null || live.status == 'created') && PromoCodeCard.visible(options)) ...[
        PromoCodeCard(api: api, orderId: widget.orderId, options: options, onChanged: _promoChanged),
        gap,
      ],
      if (paying) ..._pay(context, live!, partner, discount) else ..._status(context, live, amount),
      if (_errorKey != null) ...[
        gap,
        Semantics(liveRegion: true, child: PaymentText(s[_errorKey!], key: const Key('pay-action-error'), size: 27, color: z.dangerFg)),
      ],
      gap,
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
        Text(s['dpDirectNote'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        Text(s['dpReceiptNote'], key: const Key('pay-receipt-note'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ]),
      const SizedBox(height: 8),
      if (live != null) ...[
        PaymentLink(key: const Key('pay-details'), label: s['dpDetails'], onTap: () => _open(PaymentDetailScreen(api: widget.api, intentId: live.id))),
        PaymentLink(key: const Key('pay-dispute'), label: s['dpDispute'], muted: true, onTap: _dispute),
      ],
      PaymentLink(key: const Key('pay-history'), label: s['paymentHistory'], onTap: () => _open(PaymentHistoryScreen(api: widget.api))),
    ];
  }

  /// The sum to pay and how; "Cancel the choice" in the dock leads back to the other methods.
  /// No QR picture: the payment contract carries only the partner's instruction text.
  List<Widget> _pay(BuildContext context, PaymentIntent live, String? partner, int discount) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final option = _options!.methods.where((m) => m.kind == live.method).firstOrNull;
    final own = (live.instructions ?? option?.instructions)?.trim() ?? '';
    return [
      if (live.rejectionReason case final reason?) ...[
        ZV31Banner(key: const Key('pay-rejected'), tone: ZV31Tone.danger, title: s['dpRejectedTitle'], text: s['dpRejectedBody'].replaceFirst('{r}', reason)),
        const SizedBox(height: 16),
      ],
      const SizedBox(height: 8),
      Text(paymentMethodLabel(s, live.method!), textAlign: TextAlign.center, style: ZV31Text.subtitle.copyWith(color: z.ink)),
      const SizedBox(height: 8),
      Text(formatPrice(live.amountTenge), textAlign: TextAlign.center, style: ZV31Text.displayXl.copyWith(color: z.ink)),
      if (discount > 0)
        Text('${s['prDiscount']} −${formatPrice(discount)}', key: const Key('pay-discount'), textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      const SizedBox(height: 8),
      Text(s[paymentKinds.contains(live.method) ? 'dpHow_${live.method}' : 'dpHow_other'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.inkMuted)),
      if (partner != null) ...[
        const SizedBox(height: 4),
        Text(s['dpPartner'].replaceFirst('{name}', partner), textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
      if (own.isNotEmpty) ...[
        const SizedBox(height: 16),
        ZV31ListRow(
          key: const Key('pay-partner-instructions'),
          leading: Icon(Icons.info_outline_rounded, color: z.ink),
          title: s['dpInstructionsTitle'],
          onTap: () => showPartnerInstructions(context, own),
        ),
      ],
    ];
  }

  List<Widget> _status(BuildContext context, PaymentIntent? live, int amount) {
    final s = Strings.of(context);
    if (live != null && live.status == 'processing') {
      return [PaymentAwaitingCard(payment: live, onRefresh: () => _load(silent: true))];
    }
    if (live != null && live.paid) {
      return [
        PaymentConfirmedCard(
          payment: live,
          onReturns: () => _open(PaymentDetailScreen(api: widget.api, intentId: live.id)),
          onDone: () => Navigator.of(context).pop(true),
        ),
      ];
    }
    final options = _options!;
    if (live == null && !options.payable) {
      final known = const {'completion_not_confirmed', 'no_amount', 'already_paid'}.contains(options.blockedReason);
      return [
        PaymentCard(key: const Key('pay-blocked'), child: PaymentText(s[known ? 'dpBlocked_${options.blockedReason}' : 'dpBlocked_other'])),
      ];
    }
    return _choice(context, live);
  }

  List<Widget> _choice(BuildContext context, PaymentIntent? created) {
    final s = Strings.of(context);
    final methods = _options!.methods;
    final option = methods.where((m) => m.kind == _selected).firstOrNull;
    final reason = created?.rejectionReason;
    return [
      if (reason != null) ...[
        ZV31Banner(key: const Key('pay-rejected'), tone: ZV31Tone.danger, title: s['dpRejectedTitle'], text: s['dpRejectedBody'].replaceFirst('{r}', reason)),
        const SizedBox(height: 12),
      ],
      OrderHeading(s['dpChoose'], top: 12),
      if (methods.isEmpty)
        PaymentText(s['dpNoMethods'], key: const Key('pay-no-methods'), hint: true)
      else
        for (final m in methods) PaymentKindRow(kind: m.kind, selected: m.kind == _selected, onTap: _busy ? null : () => setState(() => _selected = m.kind)),
      // The partner's own words about the marked method, before it is chosen.
      if (option?.instructions?.trim() case final own? when own.isNotEmpty) PaymentInstructionsCard(instructions: own),
    ];
  }
}
