import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../checkout/checkout_common.dart' show networkImage;
import '../orders/orders_widgets.dart' show GradientPill;
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import 'payment_brand.dart';
import 'payment_history_screen.dart';
import 'payment_methods_screen.dart';
import 'payments_api.dart';

/// Pay for a completed, completion-confirmed order (owner decision: payment happens after
/// confirmation). Amounts come from the server intent; in DEV the provider is the mock.
/// The service summary (title/category/slot/address/photo) is display data from the order
/// card the caller already holds — it never influences the charge.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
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
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  PaymentIntent? _intent;
  List<PaymentMethod> _methods = const [];
  String? _selectedMethodId;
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
      if (!mounted) return;
      setState(() {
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

  String? _defaultMethodId(List<PaymentMethod> methods) {
    for (final m in methods) {
      if (m.isDefault) return m.id;
    }
    return methods.isEmpty ? null : methods.first.id;
  }

  Future<void> _pay() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _actionFailed = false;
    });
    try {
      var intent = _intent;
      if (intent == null || intent.status == 'failed' || intent.status == 'cancelled') {
        if (intent != null) _key = _newKey();
        intent = await widget.api.createIntent(widget.orderId, _key);
      }
      intent = await widget.api.confirm(intent.id, _selectedMethodId);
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

  Future<void> _refresh() async {
    try {
      final intent = await widget.api.orderPayment(widget.orderId);
      if (!mounted) return;
      setState(() => _intent = intent);
    } catch (_) {
      if (!mounted) return;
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
    return Scaffold(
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
                                    Text(s['orLoadFailed'], textAlign: TextAlign.center, style: zHomeText(size: u(30), color: c.ink)),
                                    SizedBox(height: u(24)),
                                    GradientPill(key: const Key('pay-retry-load'), label: s['retry'], compact: true, onPressed: _load),
                                  ],
                                ),
                              )
                            : ListView(
                                padding: EdgeInsets.fromLTRB(u(37), u(16), u(37), u(48)),
                                children: [
                                  _serviceCard(s),
                                  SizedBox(height: u(28)),
                                  _breakdownCard(s),
                                  SizedBox(height: u(32)),
                                  ..._statusSection(s),
                                  if (_actionFailed) ...[
                                    SizedBox(height: u(24)),
                                    Text(s['payActionError'], key: const Key('pay-action-error'), style: zHomeText(size: u(27), color: const Color(0xFFD92D20), height: 1.3)),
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
    );
  }

  Widget _serviceCard(Strings s) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final title = widget.serviceTitle;
    return Container(
      padding: EdgeInsets.all(u(28)),
      decoration: paymentCardDecoration(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(u(24)),
            child: SizedBox(
              width: u(210),
              height: u(176),
              child: title == null
                  ? ColoredBox(color: c.tile, child: Icon(Icons.receipt_long_outlined, size: u(64), color: c.accent))
                  : (networkImage(widget.imageUrl) ?? ColoredBox(color: c.tile, child: Icon(Icons.image_outlined, size: u(64), color: c.accent))),
            ),
          ),
          SizedBox(width: u(28)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title ?? s['payForOrder'].replaceFirst('{n}', widget.orderNumber),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.2),
                ),
                if (widget.serviceCategory != null) ...[
                  SizedBox(height: u(6)),
                  Text(widget.serviceCategory!, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(28), weight: FontWeight.w600, color: c.accent, height: 1.2)),
                ],
                if (widget.slotLabel != null) ...[
                  SizedBox(height: u(12)),
                  Row(children: [
                    Icon(Icons.calendar_month_outlined, size: u(34), color: c.icon),
                    SizedBox(width: u(12)),
                    Expanded(child: Text(widget.slotLabel!, style: zHomeText(size: u(28), color: c.ink, height: 1.25))),
                  ]),
                ],
                if (widget.streetLabel != null) ...[
                  SizedBox(height: u(10)),
                  Row(children: [
                    Icon(Icons.location_on_outlined, size: u(34), color: c.icon),
                    SizedBox(width: u(12)),
                    Expanded(child: Text(widget.streetLabel!, style: zHomeText(size: u(28), color: c.ink, height: 1.25))),
                  ]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _breakdownCard(Strings s) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final amount = _intent?.amountTenge ?? widget.amountTenge;
    final commission = _intent?.commissionTenge ?? 0;
    return Container(
      padding: EdgeInsets.all(u(30)),
      decoration: paymentCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _row(s['payServiceCost'], formatPrice(amount)),
          SizedBox(height: u(16)),
          Row(
            children: [
              Expanded(child: Text(s['payCommission'], style: zHomeText(size: u(29), color: c.ink, height: 1.25))),
              IconButton(
                tooltip: s['payCommissionInfo'],
                iconSize: u(36),
                padding: EdgeInsets.zero,
                constraints: BoxConstraints(minWidth: u(48), minHeight: u(48)),
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['payCommissionInfo']))),
                icon: Icon(Icons.info_outline_rounded, color: c.hint),
              ),
              Text(formatPrice(commission), style: zHomeText(size: u(29), weight: FontWeight.w600, color: c.ink, height: 1.25)),
            ],
          ),
          SizedBox(height: u(20)),
          Divider(height: 1, color: c.cardBorder),
          SizedBox(height: u(20)),
          Row(
            children: [
              Expanded(child: Text(s['payTotal'], style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.ink, height: 1.25))),
              Text(formatPrice(amount + commission), style: zHomeText(size: u(31), weight: FontWeight.w800, color: c.accent, height: 1.25)),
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
              Text(formatPrice(intent!.amountTenge + intent.commissionTenge), style: zHomeText(size: u(30), weight: FontWeight.w700, color: c.ink)),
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
        Text(s['payFailedTitle'], key: const Key('pay-failed'), style: zHomeText(size: u(31), weight: FontWeight.w800, color: const Color(0xFFD92D20))),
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
    final amount = (_intent?.amountTenge ?? widget.amountTenge) + (_intent?.commissionTenge ?? 0);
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
      _secureCard(s),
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

  /// Informational secure-payment row (reference 09): status decoration, not a control —
  /// there is no client-side security toggle in the payment contract.
  Widget _secureCard(Strings s) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      padding: EdgeInsets.all(u(30)),
      decoration: paymentCardDecoration(context),
      child: Row(
        children: [
          Container(
            width: u(96),
            height: u(96),
            decoration: BoxDecoration(color: c.tile, shape: BoxShape.circle),
            child: Icon(Icons.verified_user_outlined, size: u(52), color: c.accent),
          ),
          SizedBox(width: u(24)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['paySecureTitle'], style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                SizedBox(height: u(4)),
                Text(s['paySecureSub'], style: zHomeText(size: u(26), color: c.hint, height: 1.3)),
              ],
            ),
          ),
          SizedBox(width: u(16)),
          Semantics(
            label: s['paySecureTitle'],
            toggled: true,
            child: Container(
              width: u(104),
              height: u(60),
              padding: EdgeInsets.all(u(6)),
              decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(u(60))),
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  width: u(48),
                  height: u(48),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: Icon(Icons.lock_rounded, size: u(28), color: c.accent),
                ),
              ),
            ),
          ),
        ],
      ),
    );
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
                  border: Border.all(color: selected ? c.accent : c.hint, width: selected ? 3 : 2),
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
