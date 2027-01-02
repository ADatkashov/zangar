import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'estimate_parts.dart';
import 'pro_kit.dart';
import 'strings.dart';

/// V3.1 money receipt: «Получить деньги» (the server's amount and how it came), then an explicit «yes» on its own
/// step. Pops the server's [OrderPayment], or the error for the
/// payment card to explain and re-read.
class PaymentConfirmScreen extends StatefulWidget {
  const PaymentConfirmScreen({super.key, required this.api, required this.job, required this.data});
  final JobsApi api;
  final Job job;

  /// Must be [OrderPayment.confirmable].
  final OrderPayment data;

  @override
  State<PaymentConfirmScreen> createState() => _PaymentConfirmScreenState();
}

class _PaymentConfirmScreenState extends State<PaymentConfirmScreen> {
  // The client's choice comes preselected; the money may still have arrived another accepted way.
  late PaymentMethod? _method = widget.data.payment?.method;
  late final List<PaymentMethod> _methods = {
    ...widget.data.methods,
    ?widget.data.payment?.method,
  }.toList();
  bool _busy = false;
  bool _asking = false; // the second step: «did you receive it?»

  @override
  void initState() {
    super.initState();
    if (_method == null && _methods.length == 1) _method = _methods.single;
  }

  Future<void> _submit() async {
    final method = _method;
    if (_busy || method == null) return; // a double tap must not send twice
    setState(() => _busy = true);
    Object result;
    try {
      result = await jobPaymentsOf(widget.api)!.confirmPayment(
        widget.job.id,
        amountTenge: widget.data.amountTenge!,
        method: method,
      );
    } on JobsApiException catch (e) {
      result = e;
    } catch (_) {
      result = const JobsApiException(0, 'offline');
    }
    if (mounted) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_asking,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !_busy) setState(() => _asking = false);
    },
    child: _asking ? _ask(context) : _collect(context),
  );

  Widget _collect(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final job = widget.job;
    final claimed = widget.data.payment?.status == PaymentStatus.processing;
    final number = job.orderNumber;
    return DockedScaffold(
      key: const Key('payment-confirm-screen'),
      appBar: proV31BackAppBar(context, s['payGetTitle']),
      actions: [
        FilledButton(
          key: const Key('payment-confirm-next'),
          onPressed: _method == null ? null : () => setState(() => _asking = true),
          child: Text(s['payConfirmAction'], textAlign: TextAlign.center),
        ),
      ],
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ZV31StatusTag(s[claimed ? 'payAwaitConfirmTitle' : 'payAwaitClientTitle'], tone: ZV31Tone.warning),
        ),
        const SizedBox(height: 10),
        BigAmount(ProKit.money(widget.data.amountTenge!), key: const Key('payment-confirm-amount')),
        Text(
          number == null ? job.serviceTitle : '${s['orderNumberTitle'].replaceAll('{n}', number)} · ${job.serviceTitle}',
          style: ZV31Text.body.copyWith(color: z.inkMuted),
        ),
        const SizedBox(height: 16),
        Semantics(header: true, child: Text(s['payReceivedMethod'], style: ZV31Text.title.copyWith(color: z.ink))),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final m in _methods) _chip(s, z, m)]),
        if (claimed) ...[const SizedBox(height: 16), ZNotice(body: s['payAwaitConfirmBody'])],
      ],
    );
  }

  Widget _chip(Strings s, ZV31 z, PaymentMethod m) {
    final selected = _method == m;
    final radius = BorderRadius.circular(z.radiusControl);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: InkWell(
        key: Key('payment-method-${m.wire}'),
        onTap: () => setState(() => _method = m),
        borderRadius: radius,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? z.primarySoft : z.surface,
            borderRadius: radius,
            border: Border.all(color: selected ? z.primary : z.controlBorder, width: selected ? 1.5 : 1),
          ),
          child: Text(s['payMethod_${m.wire}'], style: ZV31Text.label.copyWith(color: selected ? z.onPrimarySoft : z.ink)),
        ),
      ),
    );
  }

  Widget _ask(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return DockedScaffold(
      key: const Key('payment-confirm-screen'),
      appBar: proV31BackAppBar(context, s['payConfirmScreenTitle']),
      actions: [
        FilledButton(
          key: const Key('payment-confirm-submit'),
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? '…' : s['payConfirmSubmit'], textAlign: TextAlign.center),
        ),
        TextButton(
          key: const Key('payment-confirm-cancel'),
          onPressed: _busy ? null : () => setState(() => _asking = false),
          child: Text(s['estDialogBack']),
        ),
      ],
      children: [
        Semantics(header: true, child: Text(s['payConfirmQuestion'], style: ZV31Text.title.copyWith(color: z.ink))),
        const SizedBox(height: 12),
        AmountRow(s['payReceivedAmount'], ProKit.money(widget.data.amountTenge!), strong: true),
        AmountRow(s['payMethod'], s['payMethod_${_method!.wire}']),
        const SizedBox(height: 8),
        ZNotice(
          key: const Key('payment-confirm-warning'),
          tone: ZV31Tone.warning,
          title: s['payIrreversibleTitle'],
          body: s['payConfirmWarning'],
        ),
        const SizedBox(height: 8),
        ZNotice(body: s['payNotBank']),
      ],
    );
  }
}
