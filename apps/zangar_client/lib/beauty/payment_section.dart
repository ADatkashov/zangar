import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../marketing/growth_api.dart';
import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';

/// Payment goes straight to the salon: the client chooses how, pays, and says so; the salon confirms.
class PaymentSection extends StatefulWidget {
  const PaymentSection({super.key, required this.version, required this.store, required this.item, required this.onChanged});

  /// Grows when the visit was read again; the payment is then read again too.
  final int version;
  final BeautyStore store;
  final ClientAppointment item;
  final Future<void> Function() onChanged;

  static const methods = {'cash': 'bePayCash', 'transfer': 'bePayTransfer', 'partner_qr': 'bePayQr'};

  @override
  State<PaymentSection> createState() => _PaymentSectionState();
}

class _PaymentSectionState extends State<PaymentSection> {
  Payment? _payment;
  bool _failed = false;
  bool _busy = false;
  bool _outdated = false;

  bool get _relevant => !const {'cancelled', 'declined', 'no_show'}.contains(widget.item.visit.status);

  @override
  void initState() {
    super.initState();
    if (_relevant) unawaited(_load());
  }

  @override
  void didUpdateWidget(PaymentSection old) {
    super.didUpdateWidget(old);
    if (old.version == widget.version) return;
    // Not while an action is in flight: its answer must reach the screen first.
    if (_busy) {
      _outdated = true;
    } else if (_relevant) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final payment = await widget.store.api.payment(widget.item.visit.id);
      if (mounted) setState(() => _payment = payment);
    } on BeautyException {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _run(Future<Payment> Function() action) async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final payment = await action();
      if (mounted) setState(() => _payment = payment);
      await widget.store.loadAppointments();
    } on BeautyException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(s, e))));
      await widget.onChanged();
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (_outdated && _relevant) unawaited(_load());
    _outdated = false;
  }

  Future<void> _choose(String id, String method) {
    final growth = signedInGrowthOf(context);
    return _run(() async {
      final payment = await widget.store.api.choosePayment(id, method);
      reportMarketingEvent(growth, 'payment_method_selected', dedupeKey: marketingEventKey('pm'), props: {'method': method}, service: beautyDirection);
      return payment;
    });
  }

  String _state(Strings s, Payment p) => s[switch (p.status) {
        'processing' => 'bePayWaiting',
        'succeeded' => 'bePayDone',
        'disputed' => 'bePayDisputed',
        _ => widget.item.visit.status == 'completed' ? 'bePayChoose' : 'bePayLater',
      }];

  @override
  Widget build(BuildContext context) {
    if (!_relevant) return const SizedBox.shrink();
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return Padding(
      key: const Key('payment-section'),
      padding: const EdgeInsets.only(top: 4),
      child: SizedBox(
        width: double.infinity,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text(s['bePayment'], style: ZV31Text.section.copyWith(color: z.ink))),
          const SizedBox(height: 8),
          ..._content(context),
          const SizedBox(height: 8),
          Text(s['bePayHint'], style: ZV31Text.caption.copyWith(color: z.inkMuted)),
        ]),
      ),
    );
  }

  /// V3.1 outlined pill; the chosen one is tinted.
  Widget _method(BuildContext context, String key, String label, bool selected, VoidCallback? onTap) {
    final z = ZV31.of(context);
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: OutlinedButton(
        key: Key(key),
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          shape: const StadiumBorder(),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          backgroundColor: selected ? z.primarySoft : null,
          foregroundColor: selected ? z.onPrimarySoft : z.ink,
          disabledForegroundColor: selected ? z.onPrimarySoft : z.disabledInk,
          side: BorderSide(color: selected ? z.primary : z.controlBorder),
          textStyle: ZV31Text.label,
        ),
        child: Text(label),
      ),
    );
  }

  List<Widget> _content(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final p = _payment;
    if (p == null) {
      return [
        if (_failed) TextButton(key: const Key('payment-retry'), onPressed: _load, child: Text(s['retry'])) else const Center(child: CircularProgressIndicator()),
      ];
    }
    final open = const {'not_selected', 'created', 'disputed'}.contains(p.status);
    final id = widget.item.visit.id;
    return [
      Text(_state(s, p), key: Key('payment-${p.status}'), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
      if (p.rejectionReason != null && p.status == 'disputed') Text(p.rejectionReason!, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final m in PaymentSection.methods.entries)
          if (open || p.method == m.key) _method(context, 'pay-${m.key}', s[m.value], p.method == m.key, !open || _busy ? null : () => _choose(id, m.key)),
      ]),
      if (open && p.method != null && widget.item.visit.status == 'completed') ...[
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('payment-claim'),
            onPressed: _busy ? null : () => _run(() => widget.store.api.claimPayment(id)),
            child: Text(s['bePayClaim'], textAlign: TextAlign.center),
          ),
        ),
      ],
    ];
  }
}
