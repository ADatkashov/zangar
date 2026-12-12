import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatPrice;
import '../ui/theme.dart';
import 'payment_history_screen.dart';
import 'payment_methods_screen.dart';
import 'payments_api.dart';

/// Pay for a completed, completion-confirmed order (owner decision: payment happens after
/// confirmation). Amounts come from the server intent; in DEV the provider is the mock.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.api, required this.orderId, required this.orderNumber, required this.amountTenge});

  final PaymentsApi api;
  final String orderId;
  final String orderNumber;
  final int amountTenge;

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
    return Scaffold(
      appBar: AppBar(title: Text(s['payTitle'])),
      body: _loading
          ? const Center(child: CircularProgressIndicator(key: Key('pay-loading')))
          : _loadFailed
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(s['orLoadFailed'], textAlign: TextAlign.center),
                      const SizedBox(height: ZSpace.md),
                      FilledButton(key: const Key('pay-retry-load'), onPressed: _load, child: Text(s['retry'])),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(ZSpace.md),
                  children: [
                    ZCard(
                      child: Row(children: [
                        const Icon(Icons.receipt_long_outlined),
                        const SizedBox(width: ZSpace.sm),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s['payForOrder'].replaceFirst('{n}', widget.orderNumber), style: Theme.of(context).textTheme.titleMedium),
                            Text(formatPrice(_intent?.amountTenge ?? widget.amountTenge), style: Theme.of(context).textTheme.bodyMedium),
                          ]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: ZSpace.md),
                    ZCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _row(s['payServiceCost'], formatPrice(_intent?.amountTenge ?? widget.amountTenge)),
                          const SizedBox(height: ZSpace.xs),
                          _row(s['payCommission'], formatPrice(_intent?.commissionTenge ?? 0)),
                          const SizedBox(height: ZSpace.sm),
                          const Divider(height: 1),
                          const SizedBox(height: ZSpace.sm),
                          _row(s['payTotal'], formatPrice((_intent?.amountTenge ?? widget.amountTenge) + (_intent?.commissionTenge ?? 0)), bold: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: ZSpace.md),
                    ..._statusSection(s),
                    if (_actionFailed) ...[
                      const SizedBox(height: ZSpace.md),
                      Text(s['payActionError'], key: const Key('pay-action-error'), style: TextStyle(color: ZangarColors.of(context).danger)),
                    ],
                    const SizedBox(height: ZSpace.md),
                    Center(child: TextButton(key: const Key('pay-history'), onPressed: _openHistory, child: Text(s['paymentHistory']))),
                  ],
                ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    final style = bold ? Theme.of(context).textTheme.titleMedium : Theme.of(context).textTheme.bodyLarge;
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(value, style: bold ? style?.copyWith(color: ZangarColors.of(context).primary) : style),
      ],
    );
  }

  List<Widget> _statusSection(Strings s) {
    final intent = _intent;
    final status = intent?.status;
    if (status == 'succeeded' || status == 'refunded' || status == 'partially_refunded') {
      return [
        ZCard(
          key: const Key('pay-success'),
          child: Column(
            children: [
              Icon(Icons.check_circle_outline, size: 48, color: ZangarColors.of(context).primary),
              const SizedBox(height: ZSpace.sm),
              Text(s['paySucceededTitle'], style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: ZSpace.xs),
              Text(formatPrice(intent!.amountTenge + intent.commissionTenge), style: Theme.of(context).textTheme.titleMedium),
              if (intent.refundedTenge > 0) ...[
                const SizedBox(height: ZSpace.xs),
                Text(s['payRefundedAmount'].replaceFirst('{amount}', formatPrice(intent.refundedTenge))),
              ],
              const SizedBox(height: ZSpace.md),
              FilledButton(key: const Key('pay-done'), onPressed: () => Navigator.of(context).pop(true), child: Text(s['payDone'])),
            ],
          ),
        ),
      ];
    }
    if (status == 'failed') {
      return [
        Text(s['payFailedTitle'], key: const Key('pay-failed'), style: TextStyle(color: ZangarColors.of(context).danger, fontWeight: FontWeight.w700)),
        const SizedBox(height: ZSpace.md),
        ..._methodChoices(s),
        const SizedBox(height: ZSpace.md),
        FilledButton(key: const Key('pay-retry'), onPressed: _busy || _methods.isEmpty ? null : _pay, child: Text(s['retryPay'])),
      ];
    }
    if (status == 'processing') {
      return [
        ZCard(
          key: const Key('pay-processing'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s['payProcessing']),
              const SizedBox(height: ZSpace.md),
              OutlinedButton.icon(key: const Key('pay-refresh'), onPressed: _busy ? null : _refresh, icon: const Icon(Icons.refresh), label: Text(s['refresh'])),
            ],
          ),
        ),
      ];
    }
    // No intent yet, or a fresh 'created' one: choose a method and pay.
    return [
      Text(s['payChooseMethod'], style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: ZSpace.sm),
      ..._methodChoices(s),
      const SizedBox(height: ZSpace.sm),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(key: const Key('pay-add-method'), onPressed: _openMethods, icon: const Icon(Icons.add), label: Text(s['addMethod'])),
      ),
      const SizedBox(height: ZSpace.md),
      FilledButton(
        key: const Key('pay-confirm'),
        onPressed: _busy || _methods.isEmpty ? null : _pay,
        child: _busy
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
            : Text(s['payButton'].replaceFirst('{amount}', formatPrice((_intent?.amountTenge ?? widget.amountTenge) + (_intent?.commissionTenge ?? 0)))),
      ),
      if (intent != null) ...[
        const SizedBox(height: ZSpace.sm),
        Center(child: TextButton(key: const Key('pay-cancel'), onPressed: _busy ? null : _cancel, child: Text(s['payCancel']))),
      ],
    ];
  }

  List<Widget> _methodChoices(Strings s) {
    if (_methods.isEmpty) return [Text(s['payNoMethods'])];
    return [for (final m in _methods) _methodRow(m)];
  }

  Widget _methodRow(PaymentMethod m) {
    final s = Strings.of(context);
    final selected = m.id == _selectedMethodId;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: ZCard(
        key: ValueKey('pay-method-${m.id}'),
        onTap: () => setState(() => _selectedMethodId = m.id),
        child: Row(
          children: [
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: selected ? z.primary : z.muted),
            const SizedBox(width: ZSpace.sm),
            Expanded(child: Text('${m.brand} •••• ${m.last4}')),
            if (m.isDefault) Text(s['payDefault'], style: TextStyle(color: z.muted, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
