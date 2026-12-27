import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_widgets.dart' show GradientPill;
import '../ui/ref_colors.dart';
import '../ui/strings.dart';
import 'payment_brand.dart';
import 'payment_history_screen.dart';
import 'payments_api.dart';

/// Saved payment methods (reference 21). In DEV/TEST these are mock entries (the backend
/// labels them as such); a real PSP tokenization contract replaces them later without
/// changing this screen's shapes. The highlighted card is the server-side default —
/// there is no set-default endpoint, so rows are display + delete, never fake radios.
class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key, required this.api});

  final PaymentsApi api;

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  List<PaymentMethod>? _methods;
  bool _failed = false;
  bool _busy = false;
  bool _addFailed = false;
  bool _showAddForm = false;
  final _brand = TextEditingController();
  final _last4 = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _brand.dispose();
    _last4.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final methods = await widget.api.methods();
      if (!mounted) return;
      setState(() => _methods = methods);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _add() async {
    final brand = _brand.text.trim();
    final last4 = _last4.text.trim();
    if (brand.isEmpty || last4.length != 4 || _busy) return;
    setState(() {
      _busy = true;
      _addFailed = false;
    });
    try {
      await widget.api.createMethod(brand, last4);
      _brand.clear();
      _last4.clear();
      if (!mounted) return;
      setState(() => _showAddForm = false);
      await _load();
    } catch (_) {
      if (!mounted) return;
      setState(() => _addFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(String id) async {
    try {
      await widget.api.deleteMethod(id);
      if (!mounted) return;
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['payActionError'])));
    }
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
                  ZCheckoutHeader(title: s['paymentMethods'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(u(37), u(8), u(37), u(48)),
                      children: [
                        Text(s['payMockNote'], style: zHomeText(size: u(25), color: c.hint, height: 1.35)),
                        SizedBox(height: u(28)),
                        if (_methods == null && !_failed)
                          const Center(child: CircularProgressIndicator(key: Key('methods-loading')))
                        else if (_failed && _methods == null)
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(s['payLoadFailed'], textAlign: TextAlign.center, style: zHomeText(size: u(30), color: c.ink)),
                                SizedBox(height: u(24)),
                                GradientPill(key: const Key('methods-retry'), label: s['retry'], compact: true, onPressed: _load),
                              ],
                            ),
                          )
                        else ...[
                          if (_methods!.isEmpty)
                            Text(s['payNoMethods'], key: const Key('methods-empty'), style: zHomeText(size: u(28), color: c.hint))
                          else ...[
                            ...?_mainSection(s),
                            if (_methods!.any((m) => !m.isDefault)) ...[
                              SizedBox(height: u(28)),
                              Text(s['payOtherMethods'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
                              SizedBox(height: u(20)),
                              Container(
                                decoration: paymentCardDecoration(context),
                                child: Column(
                                  children: [
                                    for (var i = 0; i < _otherMethods.length; i++) ...[
                                      if (i > 0) Divider(height: 1, indent: u(30), endIndent: u(30), color: c.cardBorder),
                                      _methodRow(_otherMethods[i], highlighted: false),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ],
                        SizedBox(height: u(32)),
                        if (!_showAddForm)
                          Semantics(
                            button: true,
                            label: s['addMethod'],
                            child: InkWell(
                              key: const Key('method-add-toggle'),
                              borderRadius: BorderRadius.circular(u(60)),
                              onTap: () => setState(() => _showAddForm = true),
                              child: Container(
                                padding: EdgeInsets.symmetric(horizontal: u(36), vertical: u(26)),
                                decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(u(60))),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.add_rounded, size: u(38), color: c.accent),
                                    SizedBox(width: u(10)),
                                    Text(s['addMethod'], style: zHomeText(size: u(30), weight: FontWeight.w700, color: c.accent)),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else ...[
                          TextField(
                            key: const Key('method-brand'),
                            controller: _brand,
                            inputFormatters: [LengthLimitingTextInputFormatter(40)],
                            style: zHomeText(size: u(29), color: c.ink),
                            decoration: InputDecoration(labelText: s['methodBrand'], labelStyle: zHomeText(size: u(27), color: c.hint)),
                          ),
                          SizedBox(height: u(16)),
                          TextField(
                            key: const Key('method-last4'),
                            controller: _last4,
                            style: zHomeText(size: u(29), color: c.ink),
                            keyboardType: TextInputType.number,
                            maxLength: 4,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: InputDecoration(labelText: s['methodLast4'], labelStyle: zHomeText(size: u(27), color: c.hint), counterText: ''),
                          ),
                          if (_addFailed) ...[
                            SizedBox(height: u(12)),
                            Text(s['payActionError'], style: zHomeText(size: u(27), color: refDanger)),
                          ],
                          SizedBox(height: u(24)),
                          GradientPill(key: const Key('method-add'), label: s['addMethod'], busy: _busy, onPressed: _busy ? null : _add),
                        ],
                        SizedBox(height: u(28)),
                        Container(
                          decoration: paymentCardDecoration(context),
                          child: InkWell(
                            key: const Key('methods-history'),
                            borderRadius: BorderRadius.circular(u(24)),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(builder: (_) => PaymentHistoryScreen(api: widget.api)),
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: u(26), vertical: u(18)),
                              child: Row(
                                children: [
                                  Container(
                                    width: u(80),
                                    height: u(80),
                                    decoration: BoxDecoration(color: c.tile, shape: BoxShape.circle),
                                    child: Icon(Icons.schedule_rounded, size: u(44), color: c.accent),
                                  ),
                                  SizedBox(width: u(22)),
                                  Expanded(child: Text(s['paymentHistory'], style: zHomeText(size: u(30), weight: FontWeight.w700, color: c.ink))),
                                  Icon(Icons.chevron_right_rounded, size: u(40), color: c.hint),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: u(28)),
                        _protectedCard(s),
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

  List<PaymentMethod> get _otherMethods => [for (final m in _methods ?? const <PaymentMethod>[]) if (!m.isDefault) m];

  List<Widget>? _mainSection(Strings s) {
    PaymentMethod? main;
    for (final m in _methods!) {
      if (m.isDefault) main = m;
    }
    if (main == null) return null;
    final u = context.hpx;
    return [
      Text(s['payMainMethod'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: ZHomeColors.of(context).ink)),
      SizedBox(height: u(20)),
      _methodRow(main, highlighted: true),
    ];
  }

  Widget _methodRow(PaymentMethod m, {required bool highlighted}) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      key: ValueKey('method-${m.id}'),
      padding: EdgeInsets.symmetric(horizontal: u(26), vertical: u(18)),
      decoration: highlighted
          ? BoxDecoration(
              color: c.accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(u(24)),
              border: Border.all(color: c.accent, width: 1.6),
            )
          : null,
      child: Row(
        children: [
          PaymentBrandTile(brand: m.brand),
          SizedBox(width: u(22)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.brand, maxLines: 1, overflow: TextOverflow.ellipsis, style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink)),
                SizedBox(height: u(4)),
                Text('•••• ${m.last4}', style: zHomeText(size: u(26), color: c.hint)),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('method-delete-${m.id}'),
            tooltip: m.brand,
            iconSize: u(40),
            padding: EdgeInsets.zero,
            constraints: BoxConstraints(minWidth: u(64), minHeight: u(64)),
            onPressed: () => _delete(m.id),
            icon: Icon(Icons.delete_outline_rounded, color: c.hint),
          ),
          if (highlighted)
            Container(
              width: u(64),
              height: u(64),
              decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
              child: Icon(Icons.check_rounded, size: u(38), color: Colors.white),
            ),
        ],
      ),
    );
  }

  Widget _protectedCard(Strings s) {
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Container(
      padding: EdgeInsets.all(u(24)),
      decoration: BoxDecoration(color: c.tile, borderRadius: BorderRadius.circular(u(24))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: u(80),
            height: u(80),
            decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
            child: Icon(Icons.verified_user_outlined, size: u(44), color: c.accent),
          ),
          SizedBox(width: u(24)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['payProtectedTitle'], style: zHomeText(size: u(30), weight: FontWeight.w800, color: c.ink, height: 1.2)),
                SizedBox(height: u(6)),
                Text(s['payProtectedSub'], style: zHomeText(size: u(26), color: c.hint, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
