import 'dart:math';

import 'package:material_ui/material_ui.dart';
import '../marketing/growth_api.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../orders/orders_widgets.dart' show GradientPill;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'payment_brand.dart';
import 'payment_history_screen.dart';
import 'secure_payment_card.dart';
import 'payment_methods_screen.dart';
import 'payment_widgets.dart';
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

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    return RealtimeRefresh(topics: const {RealtimeTopics.payment}, bookingId: widget.orderId, onRefresh: () async {
      if (!_busy && !_loading && !_loadFailed) await _refresh(silent: true);
    }, child: Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          return ZHomeScale(
            unit: ZHomeScale.unitFor(box.maxWidth),
            child: Builder(builder: (context) {
              final u = context.hpx;
              return Column(
                children: [
                  ZCheckoutHeader(title: s['payTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: _loading
                        ? const Center(child: CircularProgressIndicator(key: Key('pay-loading')))
                        : _loadFailed
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(s['payLoadFailed'], textAlign: TextAlign.center, style: zHomeText(size: u(30), color: c.ink)),
                                    SizedBox(height: u(24)),
                                    GradientPill(key: const Key('pay-retry-load'), label: s['retry'], compact: true, onPressed: _load),
                                  ],
                                ),
                              )
                            : ListView(
                                padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
                                children: [
                                  PaymentServiceCard(
                                    orderNumber: widget.orderNumber,
                                    title: widget.serviceTitle,
                                    category: widget.serviceCategory,
                                    slotLabel: widget.slotLabel,
                                    streetLabel: widget.streetLabel,
                                    imageUrl: widget.imageUrl,
                                  ),
                                  SizedBox(height: u(28)),
                                  _breakdownCard(s),
                                  SizedBox(height: u(32)),
                                  ..._promoSection(),
                                  ..._statusSection(s),
                                  if (_actionFailed) ...[
                                    SizedBox(height: u(24)),
                                    Text(s['payActionError'], key: const Key('pay-action-error'), style: zHomeText(size: u(27), color: refDanger, height: 1.3)),
                                  ],
                                  SizedBox(height: u(32)),
                                  Center(
                                    child: InkWell(
                                      key: const Key('pay-history'),
                                      borderRadius: BorderRadius.circular(u(20)),
                                      onTap: _openHistory,
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(16)),
                                        child: Text(s['paymentHistory'], style: zHomeText(size: u(29), weight: FontWeight.w700, color: c.accent)),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                  ),
                ],
              );
            }),
          );
        }),
      ),
    ));
  }

  List<Widget> _promoSection() {
    final Object api = widget.api;
    final options = _options;
    final open = _intent == null || const {'created', 'failed', 'cancelled'}.contains(_intent!.status);
    if (api is! PromoApi || !open || !PromoCodeCard.visible(options)) return const [];
    return [PromoCodeCard(api: api, orderId: widget.orderId, options: options!, onChanged: _promoChanged), SizedBox(height: context.hpx(32))];
  }

  Widget _breakdownCard(Strings s) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final amount = _amount;
    return Container(
      padding: EdgeInsets.all(u(30)),
      decoration: paymentCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row(s['payServiceCost'], formatPrice(amount + _discount)),
          SizedBox(height: u(20)),
          if (_discount > 0) ...[KeyedSubtree(key: const Key('pay-discount'), child: _row(s['prDiscount'], '−${formatPrice(_discount)}')), SizedBox(height: u(20))],
          Divider(height: 1, color: c.cardBorder),
          SizedBox(height: u(20)),
          Row(
            children: [
              Expanded(child: Text(s['payTotal'], style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink, height: 1.25))),
              Text(formatPrice(amount), style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.accent, height: 1.25)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Row(
      children: [
        Expanded(child: Text(label, style: zHomeText(size: u(29), color: c.ink, height: 1.25))),
        Text(value, style: zHomeText(size: u(29), weight: FontWeight.w600, color: c.ink, height: 1.25)),
      ],
    );
  }

  List<Widget> _statusSection(Strings s) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final intent = _intent;
    final status = intent?.status;
    if (status == 'succeeded' || status == 'refunded' || status == 'partially_refunded') {
      return [
        Container(
          key: const Key('pay-success'),
          padding: EdgeInsets.all(u(32)),
          decoration: paymentCardDecoration(context),
          child: Column(
            children: [
              Container(
                width: u(110),
                height: u(110),
                decoration: BoxDecoration(color: c.tile, shape: BoxShape.circle),
                child: Icon(Icons.check_rounded, size: u(60), color: c.accent),
              ),
              SizedBox(height: u(20)),
              Text(s['paySucceededTitle'], textAlign: TextAlign.center, style: zHomeText(size: u(36), weight: FontWeight.w800, color: c.ink, height: 1.2)),
              SizedBox(height: u(10)),
              Text(formatPrice(intent!.amountTenge), style: zHomeText(size: u(30), weight: FontWeight.w700, color: c.ink)),
              if (intent.refundedTenge > 0) ...[
                SizedBox(height: u(8)),
                Text(s['payRefundedAmount'].replaceFirst('{amount}', formatPrice(intent.refundedTenge)), style: zHomeText(size: u(27), color: c.hint)),
              ],
              SizedBox(height: u(28)),
              GradientPill(key: const Key('pay-done'), label: s['payDone'], onPressed: () => Navigator.of(context).pop(true)),
            ],
          ),
        ),
      ];
    }
    if (status == 'failed') {
      return [
        Text(s['payFailedTitle'], key: const Key('pay-failed'), style: zHomeText(size: u(31), weight: FontWeight.w800, color: refDanger)),
        SizedBox(height: u(24)),
        ..._methodChoices(s),
        SizedBox(height: u(28)),
        GradientPill(
          key: const Key('pay-retry'),
          label: s['retryPay'],
          busy: _busy,
          onPressed: _busy || _methods.isEmpty ? null : _pay,
        ),
      ];
    }
    if (status == 'processing') {
      return [
        Container(
          key: const Key('pay-processing'),
          padding: EdgeInsets.all(u(30)),
          decoration: paymentCardDecoration(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s['payProcessing'], style: zHomeText(size: u(29), color: c.ink, height: 1.35)),
              SizedBox(height: u(24)),
              GradientPill(key: const Key('pay-refresh'), label: s['refresh'], compact: true, onPressed: _busy ? null : _refresh),
            ],
          ),
        ),
      ];
    }
    // No intent yet, or a fresh 'created' one: choose a method and pay.
    final amount = _amount;
    return [
      Text(s['payChooseMethod'], style: zHomeText(size: u(34), weight: FontWeight.w800, color: c.ink)),
      SizedBox(height: u(20)),
      ..._methodChoices(s),
      SizedBox(height: u(20)),
      Semantics(
        button: true,
        label: s['addMethod'],
        child: InkWell(
          key: const Key('pay-add-method'),
          borderRadius: BorderRadius.circular(u(60)),
          onTap: _openMethods,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: u(36), vertical: u(20)),
            decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(u(60))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, size: u(36), color: c.accent),
                SizedBox(width: u(10)),
                Text(s['addMethod'], style: zHomeText(size: u(29), weight: FontWeight.w700, color: c.accent)),
              ],
            ),
          ),
        ),
      ),
      SizedBox(height: u(28)),
      const SecurePaymentCard(),
      SizedBox(height: u(32)),
      GradientPill(
        key: const Key('pay-confirm'),
        label: s['payButton'].replaceFirst('{amount}', formatPrice(amount)),
        busy: _busy,
        onPressed: _busy || _methods.isEmpty ? null : _pay,
      ),
      if (intent != null) ...[
        SizedBox(height: u(16)),
        Center(
          child: InkWell(
            key: const Key('pay-cancel'),
            borderRadius: BorderRadius.circular(u(20)),
            onTap: _busy ? null : _cancel,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: u(24), vertical: u(16)),
              child: Text(s['payCancel'], style: zHomeText(size: u(28), weight: FontWeight.w600, color: c.hint)),
            ),
          ),
        ),
      ],
    ];
  }

  List<Widget> _methodChoices(Strings s) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    if (_methods.isEmpty) {
      return [Text(s['payNoMethods'], style: zHomeText(size: u(28), color: c.hint))];
    }
    return [
      Container(
        decoration: paymentCardDecoration(context),
        child: Column(
          children: [
            for (var i = 0; i < _methods.length; i++) ...[
              if (i > 0) Divider(height: 1, indent: u(30), endIndent: u(30), color: c.cardBorder),
              _methodRow(_methods[i]),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _methodRow(PaymentMethod m) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final s = Strings.of(context);
    final selected = m.id == _selectedMethodId;
    return Semantics(
      button: true,
      selected: selected,
      label: m.brand,
      child: InkWell(
        key: ValueKey('pay-method-${m.id}'),
        borderRadius: BorderRadius.circular(u(32)),
        onTap: () => setState(() => _selectedMethodId = m.id),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: u(28), vertical: u(22)),
          child: Row(
            children: [
              Container(
                width: u(48),
                height: u(48),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? c.accent : c.dotIdle, width: selected ? 3 : 2),
                ),
                child: selected ? Center(child: Container(width: u(22), height: u(22), decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle))) : null,
              ),
              SizedBox(width: u(20)),
              PaymentBrandTile(brand: m.brand),
              SizedBox(width: u(22)),
              Expanded(child: Text(m.brand, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(30), weight: FontWeight.w700, color: c.ink))),
              if (m.isDefault) Text(s['payDefault'], style: zHomeText(size: u(25), color: c.hint)),
            ],
          ),
        ),
      ),
    );
  }
}
