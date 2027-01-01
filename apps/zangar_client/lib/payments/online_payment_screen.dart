import 'dart:math';

import 'package:material_ui/material_ui.dart';
import '../marketing/growth_api.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../orders/orders_widgets.dart' show GradientPill;
import '../orders/order_parts.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'payment_history_screen.dart';
import 'secure_payment_card.dart';
import 'payment_methods_screen.dart';
import 'payment_widgets.dart';
import 'payment_breakdown_card.dart';
import 'payments_api.dart';
import 'promo_code_card.dart';

/// The `online` mode of [PaymentScreen] (a real PSP later, the mock in DEV/TEST): pay for a
/// completed, completion-confirmed order (owner decision: payment happens after confirmation). Amounts come from the server intent; in DEV the provider is the mock.
/// The service summary (title/category/slot/address/photo) is display data from the order
/// card the caller already holds — it never influences the charge.
class OnlinePaymentScreen extends StatefulWidget {
  const OnlinePaymentScreen({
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
  State<OnlinePaymentScreen> createState() => _OnlinePaymentScreenState();
}

class _OnlinePaymentScreenState extends State<OnlinePaymentScreen> {
  PaymentIntent? _intent;
  PaymentOptions? _options;
  List<PaymentMethod> _methods = const [];
  String? _selectedMethodId;
  bool _methodReported = false;
  bool _loading = true;
  bool _busy = false;
  bool _loadFailed = false;
  bool _actionFailed = false;
  late String _key = _newKey();

  String _newKey() => 'pay-${widget.orderId}-${DateTime.now().millisecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final methods = await widget.api.methods();
      final intent = await widget.api.orderPayment(widget.orderId);
      final options = await _readOptions();
      if (!mounted) return;
      setState(() {
        _options = options;
        _methods = methods;
        _intent = intent;
        _selectedMethodId = _defaultMethodId(methods);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadFailed = true;
        _loading = false;
      });
    }
  }

  /// Only needed for the promo code and the discounted price; the screen works without it.
  Future<PaymentOptions?> _readOptions() async {
    if (widget.api is! PromoApi) return null;
    try {
      return await widget.api.paymentOptions(widget.orderId);
    } catch (_) {
      return null;
    }
  }

  /// The server cancels an unsent payment when the discount changes, so a new one needs a new key.
  Future<void> _promoChanged() async {
    final options = await _readOptions();
    if (!mounted) return;
    setState(() {
      _options = options;
      _key = _newKey();
    });
    await _refresh(silent: true);
  }

  /// What is to be paid: a live payment keeps its amount, otherwise the server's current one.
  int get _amount {
    final i = _intent;
    if (i != null && i.status != 'failed' && i.status != 'cancelled') return i.amountTenge;
    return _options?.amountTenge ?? widget.amountTenge;
  }

  int get _discount {
    final i = _intent;
    if (i != null && i.status != 'failed' && i.status != 'cancelled') return i.discountTenge;
    return _options?.discountTenge ?? 0;
  }

  String? _defaultMethodId(List<PaymentMethod> methods) {
    for (final m in methods) {
      if (m.isDefault) return m.id;
    }
    return methods.isEmpty ? null : methods.first.id;
  }

  Future<void> _pay() async {
    if (_busy) return;
    final growth = signedInGrowthOf(context);
    setState(() {
      _busy = true;
      _actionFailed = false;
    });
    try {
      final displayed = _amount;
      var intent = _intent;
      if (intent == null || intent.status == 'failed' || intent.status == 'cancelled') {
        if (intent != null) _key = _newKey();
        intent = await widget.api.createIntent(widget.orderId, _key);
      }
      if (!mounted) return;
      if (intent.orderId != widget.orderId || intent.currency != 'KZT' || intent.amountTenge <= 0) {
        setState(() => _actionFailed = true);
        return;
      }
      // A stale order card cannot authorize a different amount.
      if (intent.amountTenge != displayed) {
        setState(() => _intent = intent);
        return;
      }
      intent = await widget.api.confirm(intent.id, _selectedMethodId);
      // The kind only: never the saved method's id, brand or digits.
      if (!_methodReported) {
        _methodReported = true;
        reportMarketingEvent(growth, 'payment_method_selected', dedupeKey: marketingEventKey('pm'), props: {'method': 'card'});
      }
      if (!mounted) return;
      setState(() => _intent = intent);
    } catch (_) {
      if (!mounted) return;
      setState(() => _actionFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final intent = _intent;
    if (intent == null || _busy) return;
    setState(() => _busy = true);
    try {
      final updated = await widget.api.cancel(intent.id);
      if (!mounted) return;
      setState(() => _intent = updated);
    } catch (_) {
      if (!mounted) return;
      setState(() => _actionFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh({bool silent = false}) async {
    final before = _intent;
    try {
      final intent = await widget.api.orderPayment(widget.orderId);
      // An action that ran meanwhile has the newer answer.
      if (!mounted || (silent && (_busy || !identical(before, _intent)))) return;
      setState(() => _intent = intent);
    } catch (_) {
      if (!mounted || silent) return;
      setState(() => _actionFailed = true);
    }
  }

  Future<void> _openMethods() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PaymentMethodsScreen(api: widget.api)),
    );
    if (mounted) await _load();
  }

  Future<void> _openHistory() {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PaymentHistoryScreen(api: widget.api)),
    );
  }

  bool get _paid => const {'succeeded', 'refunded', 'partially_refunded'}.contains(_intent?.status);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return RealtimeRefresh(topics: const {RealtimeTopics.payment}, bookingId: widget.orderId, onRefresh: () async {
      if (!_busy && !_loading && !_loadFailed) await _refresh(silent: true);
    }, child: PaymentPage(
      title: s['payTitle'],
      body: (context) {
        if (_loading) return const Center(child: CircularProgressIndicator(key: Key('pay-loading')));
        if (_loadFailed) return PaymentLoadFailed(retryKey: const Key('pay-retry-load'), onRetry: _load);
        if (_paid) return _success(context);
        if (_intent?.status == 'failed') return _failed(context);
        final dock = _dock(s);
        return Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                PaymentServiceCard(
                  orderNumber: widget.orderNumber,
                  title: widget.serviceTitle,
                  category: widget.serviceCategory,
                  slotLabel: widget.slotLabel,
                  streetLabel: widget.streetLabel,
                  imageUrl: widget.imageUrl,
                ),
                const SizedBox(height: 12),
                PaymentBreakdownCard(amount: _amount, discount: _discount),
                const SizedBox(height: 12),
                ..._promoSection(),
                ..._statusSection(s),
                if (_actionFailed) ...[
                  const SizedBox(height: 12),
                  Text(s['payActionError'], key: const Key('pay-action-error'), style: ZV31Text.caption.copyWith(color: z.dangerFg)),
                ],
                const SizedBox(height: 8),
                PaymentLink(key: const Key('pay-history'), label: s['paymentHistory'], onTap: _openHistory),
              ],
            ),
          ),
          if (dock.isNotEmpty) OrderDock(children: dock),
        ]);
      },
    ));
  }

  Widget _success(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final intent = _intent!;
    return Column(key: const Key('pay-success'), children: [
      Expanded(
        child: OrderResult(
          title: s['paySucceededTitle'],
          body: s['paySucceededBody'].replaceFirst('{amount}', formatPrice(intent.amountTenge)).replaceFirst('{n}', widget.orderNumber),
          children: [
            if (intent.refundedTenge > 0) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s['payRefundedAmount'].replaceFirst('{amount}', formatPrice(intent.refundedTenge)), textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: z.inkMuted))),
            const SizedBox(height: 16),
            PaymentLink(key: const Key('pay-history'), label: s['paymentHistory'], onTap: _openHistory),
          ],
        ),
      ),
      OrderDock(children: [GradientPill(key: const Key('pay-done'), label: s['payDone'], onPressed: () => Navigator.of(context).pop(true))]),
    ]);
  }

  /// The declined payment takes the whole screen (V3.1 127:104075); the saved methods stay, to pick another one.
  Widget _failed(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Column(children: [
      Expanded(
        child: OrderResult(
          failed: true,
          title: s['payFailedTitle'],
          titleKey: const Key('pay-failed'),
          body: s['payFailedBody'],
          children: [
            const SizedBox(height: 16),
            ..._methodChoices(s),
            if (_actionFailed) Text(s['payActionError'], key: const Key('pay-action-error'), style: ZV31Text.caption.copyWith(color: z.dangerFg)),
            PaymentLink(key: const Key('pay-history'), label: s['paymentHistory'], onTap: _openHistory),
          ],
        ),
      ),
      OrderDock(children: _dock(s)),
    ]);
  }

  /// Retry after a failure, or pay and cancel while a method is being chosen.
  List<Widget> _dock(Strings s) {
    final intent = _intent;
    if (intent?.status == 'processing') return const [];
    if (intent?.status == 'failed') {
      return [GradientPill(key: const Key('pay-retry'), label: s['retryPay'], busy: _busy, onPressed: _busy || _methods.isEmpty ? null : _pay)];
    }
    return [
      GradientPill(
        key: const Key('pay-confirm'),
        label: s['payButton'].replaceFirst('{amount}', formatPrice(_amount)),
        busy: _busy,
        onPressed: _busy || _methods.isEmpty ? null : _pay,
      ),
      if (intent != null) PaymentLink(key: const Key('pay-cancel'), label: s['payCancel'], muted: true, onTap: _busy ? null : _cancel),
    ];
  }

  List<Widget> _promoSection() {
    final Object api = widget.api;
    final options = _options;
    final open = _intent == null || const {'created', 'failed', 'cancelled'}.contains(_intent!.status);
    if (api is! PromoApi || !open || !PromoCodeCard.visible(options)) return const [];
    return [PromoCodeCard(api: api, orderId: widget.orderId, options: options!, onChanged: _promoChanged), const SizedBox(height: 12)];
  }

  List<Widget> _statusSection(Strings s) {
    final status = _intent?.status;
    if (status == 'processing') {
      return [
        PaymentCard(
          key: const Key('pay-processing'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PaymentText(s['payProcessing']),
            const SizedBox(height: 16),
            GradientPill(key: const Key('pay-refresh'), label: s['refresh'], compact: true, onPressed: _busy ? null : _refresh),
          ]),
        ),
      ];
    }
    // No intent yet, or a fresh 'created' one: choose a method and pay.
    return [
      OrderHeading(s['payChooseMethod'], top: 4),
      ..._methodChoices(s),
      const SizedBox(height: 8),
      OutlinedButton.icon(key: const Key('pay-add-method'), onPressed: _openMethods, icon: const Icon(Icons.add_rounded), label: Text(s['addMethod'])),
      const SizedBox(height: 12),
      const SecurePaymentCard(),
    ];
  }

  List<Widget> _methodChoices(Strings s) {
    if (_methods.isEmpty) return [PaymentText(s['payNoMethods'], hint: true)];
    return [
      Card(
        child: Column(children: [
          for (var i = 0; i < _methods.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: ZV31.of(context).divider),
            _methodRow(_methods[i]),
          ],
        ]),
      ),
    ];
  }

  Widget _methodRow(PaymentMethod m) {
    final z = ZV31.of(context);
    final s = Strings.of(context);
    final selected = m.id == _selectedMethodId;
    return Semantics(
      button: true,
      selected: selected,
      label: m.brand,
      child: InkWell(
        key: ValueKey('pay-method-${m.id}'),
        borderRadius: BorderRadius.circular(z.radiusCard),
        onTap: () => setState(() => _selectedMethodId = m.id),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(children: [
              Icon(Icons.credit_card_rounded, size: 24, color: z.ink),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.brand, maxLines: 1, overflow: TextOverflow.ellipsis, style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
                  if (m.isDefault) Text(s['payDefault'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                ]),
              ),
              const SizedBox(width: 8),
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 22, color: selected ? z.primary : z.controlBorder),
            ]),
          ),
        ),
      ),
    );
  }
}
