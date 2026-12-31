import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../jobs/jobs_api.dart';
import '../jobs/models.dart';
import 'pro_chrome.dart';
import 'pro_kit.dart';
import 'report_order_header.dart';
import 'strings.dart';

/// Confirmation step of money receipt: the server's amount and the method, then an explicit «yes».
/// Full screen in the composition of ref 54. Pops the server's [OrderPayment], or the error for the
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
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    final job = widget.job;
    final dark = ProKit.dark(context);
    final heading = TextStyle(fontFamily: zV31FontFamily, fontSize: 17, fontWeight: FontWeight.w800, color: z.ink, height: 1.25);
    // Pinned actions would leave almost no room for the amount and the warning at large text: there
    // they end the scrolled content instead.
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final actions = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          key: const Key('payment-confirm-submit'),
          onPressed: _busy || _method == null ? null : _submit,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            backgroundColor: ProKit.ctaOf(context),
            foregroundColor: ProKit.onCtaOf(context),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: t.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          child: Text(_busy ? '…' : s['payConfirmSubmit'], textAlign: TextAlign.center),
        ),
        const SizedBox(height: ZSpace.sm),
        OutlinedButton(
          key: const Key('payment-confirm-cancel'),
          onPressed: _busy ? null : () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: z.ink,
            side: BorderSide(color: z.outline),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(s['cancelVerb'], textAlign: TextAlign.center),
        ),
      ],
    );
    return Scaffold(
      appBar: proSubAppBar(context, s['payConfirmScreenTitle']),
      body: ListView(
        key: const Key('payment-confirm-screen'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        children: [
          ZCard(
            padding: const EdgeInsets.all(12),
            child: ReportOrderHeader(
              tile: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.payments_outlined, color: z.primary, size: 26),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(job.orderNumber == null ? job.serviceTitle : s['orderNumberTitle'].replaceAll('{n}', job.orderNumber!), style: heading),
                  if (job.orderNumber != null) Text(job.serviceTitle, style: t.bodyMedium?.copyWith(color: z.muted)),
                ],
              ),
              pill: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: ProPalette.tile(dark), borderRadius: BorderRadius.circular(999)),
                child: Text(s['payConfirmPill'], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: z.primary)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          ZCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['payReceivedAmount'], style: heading),
                const SizedBox(height: ZSpace.xs),
                Text(
                  ProKit.money(widget.data.amountTenge!),
                  key: const Key('payment-confirm-amount'),
                  style: TextStyle(fontFamily: zV31FontFamily, fontSize: 28, fontWeight: FontWeight.w800, color: z.primary),
                ),
                Divider(height: 24, color: z.outline.withValues(alpha: 0.6)),
                Text(s['payReceivedMethod'], style: heading),
                for (final m in _methods) _methodRow(s, z, m),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            key: const Key('payment-confirm-warning'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: z.pending.bg, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s['payConfirmQuestion'], style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: z.pending.fg, height: 1.3)),
                const SizedBox(height: 4),
                Text('${s['payConfirmWarning']} ${s['payNotBank']}', style: t.bodySmall?.copyWith(color: z.pending.fg)),
              ],
            ),
          ),
          if (largeText) ...[const SizedBox(height: ZSpace.md), actions],
        ],
      ),
      bottomNavigationBar: largeText
          ? null
          : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: actions)),
    );
  }

  Widget _methodRow(Strings s, ZangarColors z, PaymentMethod m) {
    final selected = _method == m;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: InkWell(
        key: Key('payment-method-${m.wire}'),
        onTap: _busy ? null : () => setState(() => _method = m),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ZSpace.minTarget),
          child: Row(
            children: [
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: selected ? z.primary : z.muted),
              const SizedBox(width: 12),
              Expanded(child: Text(s['payMethod_${m.wire}'], style: TextStyle(fontSize: 15.5, color: z.ink))),
            ],
          ),
        ),
      ),
    );
  }
}
