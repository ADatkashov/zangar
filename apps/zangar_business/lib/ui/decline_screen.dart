import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import 'order_v31.dart';
import 'strings.dart';
import 'unsaved_changes_guard.dart';

/// The decline-reason taxonomy (B3, ref 23): the same codes the server accepts.
const declineReasons = ['no_specialists', 'overloaded', 'out_of_scope', 'out_of_area', 'other'];

/// Full-screen decline flow (BZ-V3-051): reason cards and the customer-notification note. Returns the
/// chosen reason code, or null when cancelled. The server's comment is optional and the frame draws none.
Future<String?> showDeclineScreen(BuildContext context, Order order) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(builder: (_) => DeclineOrderScreen(order: order)),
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

  /// BZ-V3-051: the reasons the server accepts and the one destructive button.
  @override
  Widget build(BuildContext context) => UnsavedChangesGuard(
    controllers: const [],
    extraDirty: _reason != 'no_specialists',
    child: OrderFlowScaffold(
      backKey: const Key('decline-cancel'),
      footer: [
        Builder(
          builder: (context) => FilledButton(
            key: const Key('decline-confirm'),
            onPressed: () => Navigator.pop(context, _reason),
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
        Text(s['declineInfoNote'], key: const Key('decline-info-note'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
      ],
    );
  }
}
