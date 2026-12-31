import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../marketing/growth_api.dart';
import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';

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
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), 0, u(37), u(18)),
      child: BeautyCard(
        key: const Key('payment-section'),
        child: SizedBox(
          width: double.infinity,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s['bePayment'], style: zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink)),
            Text(s['bePayHint'], style: zHomeText(size: u(25), color: c.hint, height: 1.3)),
            SizedBox(height: u(14)),
            ..._content(context),
          ]),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final p = _payment;
    if (p == null) {
      return [
        if (_failed) TextButton(key: const Key('payment-retry'), onPressed: _load, child: Text(s['retry'])) else const Center(child: CircularProgressIndicator()),
      ];
    }
    final open = const {'not_selected', 'created', 'disputed'}.contains(p.status);
    final id = widget.item.visit.id;
    return [
      Text(_state(s, p), key: Key('payment-${p.status}'), style: zHomeText(size: u(28), weight: FontWeight.w700, color: c.ink)),
      if (p.rejectionReason != null && p.status == 'disputed') Text(p.rejectionReason!, style: zHomeText(size: u(26), color: c.hint)),
      SizedBox(height: u(14)),
      Wrap(spacing: u(14), runSpacing: u(14), children: [
        for (final m in PaymentSection.methods.entries)
          if (open || p.method == m.key)
            BeautyChip(
              key: Key('pay-${m.key}'),
              label: s[m.value],
              selected: p.method == m.key,
              onTap: !open || _busy ? null : () => _choose(id, m.key),
            ),
      ]),
      if (open && p.method != null && widget.item.visit.status == 'completed') ...[
        SizedBox(height: u(18)),
        BeautyButton(key: const Key('payment-claim'), label: s['bePayClaim'], busy: _busy, onPressed: () => _run(() => widget.store.api.claimPayment(id))),
      ],
    ];
  }
}
