import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart' show DeclineChoice;
import 'biz_chrome.dart';
import 'order_brief_card.dart';
import 'order_presentation.dart' show kindOf, orderAddress, priceText, statusLabel;
import 'order_map_actions.dart';
import 'strings.dart';
import 'unsaved_changes_guard.dart';

/// The decline-reason taxonomy (B3, ref 23): the same codes the server accepts.
const declineReasons = ['no_specialists', 'overloaded', 'out_of_scope', 'out_of_area', 'other'];

/// Full-screen decline flow (ref 23): the order card, reason cards with
/// right-side radios, a comment that is required for «Другая причина»
/// (200 chars), the customer-notification note and pinned actions.
/// Returns null when cancelled.
Future<DeclineChoice?> showDeclineScreen(BuildContext context, Order order) {
  return Navigator.of(context).push<DeclineChoice>(
    MaterialPageRoute<DeclineChoice>(builder: (_) => DeclineOrderScreen(order: order)),
  );
}

class DeclineOrderScreen extends StatefulWidget {
  const DeclineOrderScreen({super.key, required this.order});
  final Order order;

  @override
  State<DeclineOrderScreen> createState() => _DeclineOrderScreenState();
}

class _DeclineOrderScreenState extends State<DeclineOrderScreen> {
  // Ref 23 preselects the first reason.
  String _reason = 'no_specialists';
  final _comment = TextEditingController();
  bool _commentError = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _submit() {
    final comment = _comment.text.trim();
    if (_reason == 'other' && comment.isEmpty) {
      setState(() => _commentError = true);
      return;
    }
    Navigator.pop(context, (reason: _reason, comment: comment.isEmpty ? null : comment));
  }

  Widget _orderCard(Strings s) {
    final order = widget.order;
    return OrderBriefCard(
      key: const Key('decline-order-card'),
      // The mock leads with the category; the partner order view carries only the service title.
      title: order.serviceTitle,
      titleKey: const Key('decline-service-title'),
      price: priceText(s, order),
      priceKey: const Key('decline-price'),
      // Ref 23 pill reads «Новый» for a pending order; the long queue label would wrap the title.
      status: order.status == OrderStatus.pending
          ? OrderPill(s['declineNewPill'], key: const Key('decline-status'))
          : ZStatusBadge(kind: kindOf(order.status), label: statusLabel(s, order.status)),
      footer: OrderMapActions(order: order),
      facts: [
        OrderBriefFact(Icons.calendar_month_outlined, formatSlotRange(s, order.slot, order.slotMinutes), valueKey: const Key('decline-slot')),
        OrderBriefFact(Icons.location_on_outlined, orderAddress(s, order), valueKey: const Key('decline-address')),
      ],
    );
  }

  Widget _radio(bool selected) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? const Color(0xFF7025EF) : const Color(0xFFB9B4C8), width: 2),
      ),
      child: selected
          ? Center(
              child: Container(
                width: 13,
                height: 13,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF7025EF)),
              ),
            )
          : null,
    );
  }

  Widget _reasonCard(Strings s, String code) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final selected = _reason == code;
    return Semantics(
      selected: selected,
      label: s['declineReason_$code'],
      child: Material(
        color: selected ? (dark ? const Color(0xFF2E2350) : const Color(0xFFF3EFFF)) : colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? const Color(0xFF7025EF) : colors.outline.withValues(alpha: 0.6), width: selected ? 1.6 : 1),
        ),
        child: InkWell(
          key: Key('decline-reason-$code'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _reason = code),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 10),
            child: Row(
              children: [
                Expanded(child: Text(s['declineReason_$code'], style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600))),
                const SizedBox(width: ZSpace.sm),
                _radio(selected),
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
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final order = widget.order;
    return UnsavedChangesGuard(
      controllers: [_comment],
      extraDirty: _reason != 'no_specialists',
      child: Scaffold(
      appBar: BizAppBar(
        title: Text(s['declineScreenTitle']),
        subtitle: order.orderNumber.isEmpty ? null : '${s['orderWord']} №${order.orderNumber}',
      ),
      body: ListView(
        key: const Key('decline-screen'),
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
        children: [
          _orderCard(s),
          const SizedBox(height: ZSpace.md),
          Text(s['declineReasonTitle'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.md),
          for (final code in declineReasons) ...[
            _reasonCard(s, code),
            const SizedBox(height: ZSpace.sm),
          ],
          TextField(
            key: const Key('decline-comment'),
            controller: _comment,
            maxLength: 200,
            minLines: 2,
            maxLines: 5,
            onChanged: (_) {
              if (_commentError && _comment.text.trim().isNotEmpty) setState(() => _commentError = false);
            },
            decoration: InputDecoration(
              hintText: s['declineCommentHintOther'],
              filled: true,
              fillColor: colors.card,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: _commentError ? colors.danger : colors.outline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: _commentError ? colors.danger : const Color(0xFF7025EF)),
              ),
              errorText: _commentError ? s['declineCommentRequired'] : null,
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          Container(
            key: const Key('decline-info-note'),
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
            decoration: BoxDecoration(color: dark ? const Color(0xFF1E2A3D) : const Color(0xFFEDF2F9), borderRadius: BorderRadius.circular(16)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: Color(0xFF2F6FED), size: 22),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(s['declineInfoNote'], style: theme.textTheme.bodyMedium)),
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
                key: const Key('decline-confirm'),
                onPressed: _submit,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                child: Text(s['declineSubmit']),
              ),
              const SizedBox(height: ZSpace.sm),
              OutlinedButton(
                key: const Key('decline-cancel'),
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
                  foregroundColor: const Color(0xFF7025EF),
                  side: const BorderSide(color: Color(0xFF7025EF)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(s['cancel']),
              ),
            ],
          ),
        ),
      ),
    ));
  }
}
