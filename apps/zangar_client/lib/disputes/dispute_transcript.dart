import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'thread_controller.dart';
import 'thread_message_bubble.dart';

/// The primary action of a thread without a composer: opens it (the functional two-way thread stays behind it).
class ThreadAddMessageButton extends StatelessWidget {
  const ThreadAddMessageButton({super.key, required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('thread-add-message'),
            onPressed: onPressed,
            icon: const Icon(Icons.attach_file_rounded, size: 20),
            label: Text(Strings.of(context)['thAddMessage'], textAlign: TextAlign.center),
          ),
        ),
      );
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
                    child: KeyedSubtree(
                      key: const Key('dispute-description-author'),
                      child: ZV31ChatBubble(text: text, meta: s[byBusiness ? 'thBusiness' : 'thYou'], own: true, style: ZV31BubbleStyle.soft),
                    ),
                  ),
          ),
        if (rows.isEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(s['thNoMessages'], key: const Key('thread-empty'), textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: z.inkMuted))),
        for (final m in rows) ThreadMessageBubble(key: Key('thread-message-${m.id}'), message: m, ctl: ctl, inset: false),
      ]),
    );
  }
}
