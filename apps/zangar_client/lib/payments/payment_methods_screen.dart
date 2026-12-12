import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import '../ui/theme.dart';
import 'payment_history_screen.dart';
import 'payments_api.dart';

/// Saved payment methods. In DEV/TEST these are mock entries (the backend labels them as such);
/// a real PSP tokenization contract replaces them later without changing this screen's shapes.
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
      setState(() => _addFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s['paymentMethods'])),
      body: ListView(
        padding: const EdgeInsets.all(ZSpace.md),
        children: [
          Text(s['payMockNote'], style: Theme.of(context).textTheme.bodySmall?.copyWith(color: z.muted)),
          const SizedBox(height: ZSpace.md),
          if (_methods == null && !_failed)
            const Center(child: CircularProgressIndicator(key: Key('methods-loading')))
          else if (_failed && _methods == null)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(s['orLoadFailed'], textAlign: TextAlign.center),
                  const SizedBox(height: ZSpace.md),
                  FilledButton(key: const Key('methods-retry'), onPressed: _load, child: Text(s['retry'])),
                ],
              ),
            )
          else ...[
            if (_methods!.isEmpty) Text(s['payNoMethods'], key: const Key('methods-empty')),
            for (final m in _methods!) ...[
              ZCard(
                key: ValueKey('method-${m.id}'),
                child: Row(
                  children: [
                    const Icon(Icons.payments_outlined),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(child: Text('${m.brand} •••• ${m.last4}')),
                    if (m.isDefault) Text(s['payDefault'], style: TextStyle(color: z.muted, fontSize: 12)),
                    IconButton(
                      key: ValueKey('method-delete-${m.id}'),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(m.id),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.sm),
            ],
          ],
          const SizedBox(height: ZSpace.md),
          TextField(
            key: const Key('method-brand'),
            controller: _brand,
            decoration: InputDecoration(labelText: s['methodBrand']),
          ),
          const SizedBox(height: ZSpace.sm),
          TextField(
            key: const Key('method-last4'),
            controller: _last4,
            keyboardType: TextInputType.number,
            maxLength: 4,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(labelText: s['methodLast4'], counterText: ''),
          ),
          if (_addFailed) ...[
            const SizedBox(height: ZSpace.sm),
            Text(s['payActionError'], style: TextStyle(color: z.danger)),
          ],
          const SizedBox(height: ZSpace.md),
          FilledButton(key: const Key('method-add'), onPressed: _busy ? null : _add, child: Text(s['addMethod'])),
          const SizedBox(height: ZSpace.md),
          Center(
            child: TextButton(
              key: const Key('methods-history'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => PaymentHistoryScreen(api: widget.api)),
              ),
              child: Text(s['paymentHistory']),
            ),
          ),
        ],
      ),
    );
  }
}
