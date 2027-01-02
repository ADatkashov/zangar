import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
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
    return AccountPage(
      title: s['paymentMethods'],
      backLabel: s['detailsBack'],
      children: [AccountTheme(builder: (context) => _content(context, s))],
    );
  }

  Widget _content(BuildContext context, Strings s) {
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    Widget section(String text) => Padding(padding: const EdgeInsets.only(top: 12, bottom: 10), child: Semantics(header: true, child: Text(text, style: ZV31Text.section.copyWith(color: z.ink))));
    final main = _methods?.where((m) => m.isDefault).toList() ?? const <PaymentMethod>[];
    final others = _methods?.where((m) => !m.isDefault).toList() ?? const <PaymentMethod>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s['payMockNote'], style: muted),
      const SizedBox(height: 10),
      if (_methods == null && !_failed)
        const Center(child: CircularProgressIndicator(key: Key('methods-loading')))
      else if (_failed && _methods == null) ...[
        Text(s['payLoadFailed'], textAlign: TextAlign.center, style: ZV31Text.body.copyWith(color: z.ink)),
        const SizedBox(height: 16),
        FilledButton(key: const Key('methods-retry'), onPressed: _load, child: Text(s['retry'])),
      ] else if (_methods!.isEmpty)
        Text(s['payNoMethods'], key: const Key('methods-empty'), style: ZV31Text.body.copyWith(color: z.inkMuted))
      else ...[
        if (main.isNotEmpty) ...[section(s['payMainMethod']), AccountCard(children: [for (final m in main) _methodRow(context, m)])],
        if (others.isNotEmpty) ...[section(s['payOtherMethods']), AccountCard(children: [for (final m in others) _methodRow(context, m)])],
      ],
      const SizedBox(height: 16),
      if (!_showAddForm)
        OutlinedButton.icon(key: const Key('method-add-toggle'), onPressed: () => setState(() => _showAddForm = true), icon: const Icon(Icons.add_rounded), label: Text(s['addMethod']))
      else ...[
        TextField(key: const Key('method-brand'), controller: _brand, inputFormatters: [LengthLimitingTextInputFormatter(40)], decoration: InputDecoration(labelText: s['methodBrand'])),
        const SizedBox(height: 10),
        TextField(
          key: const Key('method-last4'),
          controller: _last4,
          keyboardType: TextInputType.number,
          maxLength: 4,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: s['methodLast4'], counterText: ''),
        ),
        if (_addFailed) ...[const SizedBox(height: 8), Text(s['payActionError'], style: ZV31Text.caption.copyWith(color: z.dangerFg))],
        const SizedBox(height: 12),
        FilledButton(key: const Key('method-add'), onPressed: _busy ? null : _add, child: Text(s['addMethod'])),
      ],
      const SizedBox(height: 16),
      AccountCard(children: [
        AccountRow(key: const Key('methods-history'), icon: Icons.schedule_rounded, label: s['paymentHistory'], onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PaymentHistoryScreen(api: widget.api)))),
      ]),
      const SizedBox(height: 16),
      Text(s['payProtectedTitle'], style: ZV31Text.label.copyWith(color: z.ink)),
      Text(s['payProtectedSub'], style: muted),
    ]);
  }

  /// The default method is the server's; there is no endpoint to change it, so rows are display and delete only.
  Widget _methodRow(BuildContext context, PaymentMethod m) {
    final z = ZV31.of(context);
    return Padding(
      key: ValueKey('method-${m.id}'),
      padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
      child: Row(children: [
        PaymentBrandTile(brand: m.brand),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.brand, style: ZV31Text.subtitle.copyWith(color: z.ink)),
            Text('•••• ${m.last4}', style: ZV31Text.caption.copyWith(color: z.inkMuted)),
          ]),
        ),
        IconButton(key: ValueKey('method-delete-${m.id}'), tooltip: m.brand, onPressed: () => _delete(m.id), icon: const Icon(Icons.delete_outline_rounded)),
      ]),
    );
  }
}
