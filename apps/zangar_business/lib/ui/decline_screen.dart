import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart' show DeclineChoice;
import 'order_v31.dart';
import 'strings.dart';
import 'unsaved_changes_guard.dart';

/// The decline-reason taxonomy (B3, ref 23): the same codes the server accepts.
const declineReasons = ['no_specialists', 'overloaded', 'out_of_scope', 'out_of_area', 'other'];

/// Full-screen decline flow (BZ-V3-051): reason cards, a comment that is required for «Другая причина»
/// (200 chars) and the customer-notification note. Returns null when cancelled.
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

  Widget _reasonCard(Strings s, ZV31 z, String code) {
    final selected = _reason == code;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: MergeSemantics(
        child: Material(
          color: selected ? z.primarySoft : z.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(z.radiusControl),
            side: BorderSide(color: selected ? z.primary : z.divider),
          ),
          child: InkWell(
            key: Key('decline-reason-$code'),
            borderRadius: BorderRadius.circular(z.radiusControl),
            onTap: () => setState(() => _reason = code),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 76),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: Row(children: [
                  Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? z.primary : z.inkMuted),
                  const SizedBox(width: 24),
                  Expanded(child: Text(s['declineReason_$code'], style: ZV31Text.body.copyWith(color: z.ink))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// BZ-V3-051: the reasons the server accepts, a comment and the one destructive button.
  @override
  Widget build(BuildContext context) => UnsavedChangesGuard(
    controllers: [_comment],
    extraDirty: _reason != 'no_specialists',
    child: OrderFlowScaffold(
      backKey: const Key('decline-cancel'),
      footer: [
        Builder(
          builder: (context) => FilledButton(
            key: const Key('decline-confirm'),
            onPressed: _submit,
            style: orderDangerStyle(ZV31.of(context)),
            child: Text(Strings.of(context)['declineSubmit'], textAlign: TextAlign.center),
          ),
        ),
      ],
      body: Builder(builder: _body),
    ),
  );

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    return ListView(
      key: const Key('decline-screen'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        Semantics(header: true, child: Text(s['declineReasonTitle'], style: ZV31Text.title.copyWith(color: z.ink))),
        const SizedBox(height: 12),
        for (final code in declineReasons) ...[
          _reasonCard(s, z, code),
          const SizedBox(height: 12),
        ],
        TextField(
          key: const Key('decline-comment'),
          controller: _comment,
          maxLength: 200,
          minLines: 1,
          maxLines: 4,
          onChanged: (_) {
            if (_commentError && _comment.text.trim().isNotEmpty) setState(() => _commentError = false);
          },
          decoration: InputDecoration(hintText: s['declineCommentHintOther'], errorText: _commentError ? s['declineCommentRequired'] : null),
        ),
        const SizedBox(height: 8),
        Text(s['declineInfoNote'], key: const Key('decline-info-note'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    );
  }
}
