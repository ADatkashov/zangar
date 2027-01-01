import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/orders_widgets.dart';
import '../ui/strings.dart';
import 'thread_controller.dart';
import 'thread_message_bubble.dart';

/// Ref 26 primary action: opens the composer (the functional two-way thread stays behind it).
class ThreadAddMessageButton extends StatelessWidget {
  const ThreadAddMessageButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(45), u(16), u(45), u(16)),
      child: GradientPill(
        key: const Key('thread-add-message'),
        label: Strings.of(context)['thAddMessage'],
        icon: Icons.attach_file_rounded,
        onPressed: onPressed,
      ),
    );
  }
}

/// The correspondence as V3.1 bubbles: the description is the opener's first one. The creation message
/// repeats the description, so when its body equals it, it is drawn once, with its photos.
class DisputeTranscript extends StatelessWidget {
  const DisputeTranscript({super.key, required this.ctl, this.description, this.byBusiness = false});
  final ThreadController ctl;
  final String? description;

  /// The company opened the report: the description is theirs and says so.
  final bool byBusiness;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final msgs = ctl.messages;
    final first = msgs.isEmpty ? null : msgs.first;
    final hoist = first != null && description != null && first.body == description && (first.mine || (byBusiness && first.authorRole == 'business'));
    final rows = hoist ? msgs.skip(1).toList() : msgs;
    final text = description ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (text.isNotEmpty)
          KeyedSubtree(
            key: const Key('dispute-description'),
            child: hoist
                ? ThreadMessageBubble(message: first, ctl: ctl, inset: false)
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 300),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: z.primarySoft, borderRadius: BorderRadius.circular(z.radiusControl)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(text, style: ZV31Text.body.copyWith(color: z.onPrimarySoft)),
                            Text(s[byBusiness ? 'thBusiness' : 'thYou'], key: const Key('dispute-description-author'), style: ZV31Text.caption.copyWith(color: z.onPrimarySoft)),
                          ]),
                        ),
                      ),
                    ),
                  ),
          ),
        if (rows.isEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(s['thNoMessages'], key: const Key('thread-empty'), textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: z.inkMuted))),
        for (final m in rows) ThreadMessageBubble(key: Key('thread-message-${m.id}'), message: m, ctl: ctl, inset: false),
      ]),
    );
  }
}
