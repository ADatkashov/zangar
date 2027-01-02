import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'order_presentation.dart' show priceText;
import 'order_photos_screen.dart';
import 'order_v31.dart';
import 'price_format.dart';
import 'strings.dart';
import 'unsaved_changes_guard.dart';
import '../realtime/live_reload.dart';

/// Full-screen «Complete order» (BZ-V3-056, decision D6): the final estimate, the photo report, the mandatory reason
/// and the attestation.
/// Returns the reason when the company confirms, null when it backs out.
Future<String?> showCompleteOrderScreen(BuildContext context, Order order, OrdersApi api) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(builder: (_) => CompleteOrderScreen(order: order, api: api)),
  );
}

class CompleteOrderScreen extends StatefulWidget {
  const CompleteOrderScreen({super.key, required this.order, required this.api});
  final Order order;
  final OrdersApi api;

  @override
  State<CompleteOrderScreen> createState() => _CompleteOrderScreenState();
}

class _CompleteOrderScreenState extends State<CompleteOrderScreen> with LiveReload<CompleteOrderScreen> {
  final _reason = TextEditingController();
  bool _attested = false;
  bool _reasonError = false;
  List<OrderPhoto>? _photos;
  int? _approvedTenge;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order};

  @override
  Future<void> liveReload() => _load();

  @override
  String get liveBookingId => widget.order.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  /// Real data only: the confirmed photo count and the approved price proposals. A failure leaves the row honest («—»).
  Future<void> _load() async {
    try {
      final photos = await widget.api.photos(widget.order.id);
      if (mounted) setState(() => _photos = photos);
    } catch (_) {
      // informational only
    }
    try {
      final all = await widget.api.estimates(widget.order.id);
      final sum = all.where((e) => e.status == EstimateStatus.approved).fold<int>(0, (a, e) => a + e.amountTenge);
      if (mounted && sum > 0) setState(() => _approvedTenge = sum);
    } catch (_) {
      // informational only
    }
  }

  void _submit() {
    final reason = _reason.text.trim();
    if (reason.isEmpty) {
      setState(() => _reasonError = true);
      return;
    }
    if (!_attested) return;
    Navigator.pop(context, reason);
  }

  String _photoSummary(Strings s) {
    final photos = _photos;
    if (photos == null) return '—';
    if (photos.isEmpty) return s['completePhotosNone'];
    int of(String kind) => photos.where((p) => p.kind == kind).length;
    return s['completePhotosCount'].replaceAll('{before}', '${of('before')}').replaceAll('{after}', '${of('after')}');
  }

  /// BZ-V3-056: what the company checks before closing. The server still refuses without an approved estimate.
  @override
  Widget build(BuildContext context) => UnsavedChangesGuard(
    controllers: [_reason],
    extraDirty: _attested,
    child: OrderFlowScaffold(
      backKey: const Key('complete-cancel'),
      footer: [
        Builder(
          builder: (context) => FilledButton(
            key: const Key('complete-confirm'),
            onPressed: _attested ? _submit : null,
            child: Text(Strings.of(context)['completeSubmit']),
          ),
        ),
      ],
      body: Builder(builder: _body),
    ),
  );

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final total = _approvedTenge != null ? formatPrice(_approvedTenge!) : (priceText(s, widget.order) ?? '—');
    return ListView(
      key: const Key('complete-screen'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        Semantics(header: true, child: Text(s['completeTitle'], style: ZV31Text.title.copyWith(color: z.ink))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(s['completeFinalEstimate'], style: ZV31Text.subtitle.copyWith(color: z.ink))),
          Text(total, key: const Key('complete-estimate'), style: ZV31Text.title.copyWith(color: z.ink)),
        ]),
        const SizedBox(height: 16),
        ZV31ListRow(
          key: const Key('complete-photos'),
          title: s['completePhotoReport'],
          subtitle: _photoSummary(s),
          leading: const OrderIconTile(Icons.photo_camera_outlined),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderPhotosScreen(api: widget.api, order: widget.order))),
        ),
        const SizedBox(height: 8),
        Text(s['completeResult'], style: ZV31Text.captionStrong.copyWith(color: z.inkMuted)),
        const SizedBox(height: 4),
        TextField(
          key: const Key('complete-reason'),
          controller: _reason,
          inputFormatters: [LengthLimitingTextInputFormatter(240)],
          minLines: 1,
          maxLines: 4,
          onChanged: (_) => setState(() {
            if (_reasonError && _reason.text.trim().isNotEmpty) _reasonError = false;
          }),
          decoration: InputDecoration(
            hintText: s['completeReasonHint'],
            errorText: _reasonError ? s['completeReasonRequired'] : null,
          ),
        ),
        const SizedBox(height: 8),
        MergeSemantics(
          child: CheckboxListTile(
            key: const Key('complete-attest'),
            value: _attested,
            onChanged: (v) => setState(() => _attested = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            title: Text(s['completeAttest'], style: ZV31Text.body.copyWith(color: z.ink)),
          ),
        ),
        const SizedBox(height: 8),
        Text(s['completeInfo'], key: const Key('complete-info-note'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    );
  }
}
