import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'order_presentation.dart' show kindOf, priceText, statusLabel;
import 'biz_colors.dart';
import 'price_format.dart';
import 'strings.dart';
import 'unsaved_changes_guard.dart';
import '../realtime/live_reload.dart';

/// Full-screen «Complete order» (ref 28, decision D6): the order card, the completion checklist built from real data
/// (photo count, final price), the mandatory reason, the attestation checkbox and pinned actions.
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
  int? _photos;
  int? _approvedTenge;

  static const _violet = BizColors.brand;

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
      if (mounted) setState(() => _photos = photos.length);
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

  Widget _iconTile(IconData icon) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(color: _violet.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: _violet, size: 24),
      );

  Widget _orderCard(Strings s) {
    final theme = Theme.of(context);
    final order = widget.order;
    final price = priceText(s, order);
    return ZCard(
      key: const Key('complete-order-card'),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: _violet.withValues(alpha: 0.10), shape: BoxShape.circle),
            child: const Icon(Icons.plumbing_outlined, color: _violet, size: 30),
          ),
          const SizedBox(width: ZSpace.md),
          Expanded(
            child: Text(order.serviceTitle, key: const Key('complete-service-title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: ZSpace.sm),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (price != null) Text(price, key: const Key('complete-price'), maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.xs),
                ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String title, String value, {Key? key}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
      child: Row(
        children: [
          _iconTile(icon),
          const SizedBox(width: ZSpace.md),
          Expanded(child: Text(title, style: theme.textTheme.bodyLarge)),
          Text(value, key: key, style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _checklist(Strings s) {
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final photos = _photos;
    final total = _approvedTenge != null ? formatPrice(_approvedTenge!) : (priceText(s, widget.order) ?? '—');
    return ZCard(
      key: const Key('complete-checklist'),
      padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.xs),
      child: Column(
        children: [
          _row(Icons.photo_camera_outlined, s['completePhotoReport'],
              photos == null ? '—' : (photos == 0 ? s['completePhotosNone'] : s['completePhotosCount'].replaceAll('{n}', '$photos')), key: const Key('complete-photos')),
          Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
          _row(Icons.description_outlined, s['completeFinalEstimate'], total, key: const Key('complete-estimate')),
          Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: ZSpace.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _iconTile(Icons.fact_check_outlined),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: TextField(
                    key: const Key('complete-reason'),
                    controller: _reason,
                    maxLength: 240,
                    minLines: 2,
                    maxLines: 4,
                    onChanged: (_) => setState(() {
                      if (_reasonError && _reason.text.trim().isNotEmpty) _reasonError = false;
                    }),
                    decoration: InputDecoration(
                      labelText: s['completeResult'],
                      hintText: s['completeReasonHint'],
                      helperText: s['completeAuditNote'],
                      floatingLabelBehavior: FloatingLabelBehavior.always,
                      filled: true,
                      fillColor: dark ? BizColors.brandPanelDark : const Color(0xFFF3F1FA),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _reasonError ? colors.danger : Colors.transparent)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: _reasonError ? colors.danger : _violet)),
                      errorText: _reasonError ? s['completeReasonRequired'] : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _attestation(Strings s) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Semantics(
      checked: _attested,
      label: s['completeAttest'],
      child: Material(
        color: dark ? BizColors.brandSurfaceDark : BizColors.brandSelected,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: _violet, width: 1.6)),
        child: InkWell(
          key: const Key('complete-attest'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _attested = !_attested),
          child: Padding(
            padding: const EdgeInsets.all(ZSpace.md),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(color: _attested ? _violet : Colors.transparent, borderRadius: BorderRadius.circular(8), border: Border.all(color: _violet, width: 2)),
                  child: _attested ? const Icon(Icons.check, color: Colors.white, size: 20) : null,
                ),
                const SizedBox(width: ZSpace.md),
                Expanded(child: Text(s['completeAttest'], style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final order = widget.order;
    return UnsavedChangesGuard(
      controllers: [_reason],
      extraDirty: _attested,
      child: Scaffold(
        appBar: BizAppBar(
          title: Text(s['completeTitle']),
          subtitle: order.orderNumber.isEmpty ? null : '${s['orderWord']} №${order.orderNumber}',
        ),
        body: ListView(
          key: const Key('complete-screen'),
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
          children: [
            _orderCard(s),
            const SizedBox(height: ZSpace.md),
            Text(s['completeConfirmSection'], style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: ZSpace.sm),
            _checklist(s),
            const SizedBox(height: ZSpace.md),
            Text(s['completeMarkSection'], style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, fontSize: 18)),
            const SizedBox(height: ZSpace.sm),
            _attestation(s),
            const SizedBox(height: ZSpace.md),
            Container(
              key: const Key('complete-info-note'),
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
              decoration: BoxDecoration(color: dark ? BizColors.infoSurfaceDark : BizColors.infoSurface, borderRadius: BorderRadius.circular(16)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: BizColors.info, size: 22),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(child: Text(s['completeInfo'], style: theme.textTheme.bodyMedium)),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  key: const Key('complete-confirm'),
                  onPressed: _attested ? _submit : null,
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  child: Text(s['completeSubmit']),
                ),
                const SizedBox(height: ZSpace.sm),
                OutlinedButton(
                  key: const Key('complete-cancel'),
                  onPressed: () => Navigator.maybePop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
                    foregroundColor: _violet,
                    side: const BorderSide(color: _violet),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(s['cancel']),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
