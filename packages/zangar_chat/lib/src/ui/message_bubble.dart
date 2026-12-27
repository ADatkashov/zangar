import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../models/message.dart';
import '../strings.dart';

String _time(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// One message: the other side's on the left on a card, the own one on the right on the accent colour with what
/// happened to it underneath.
class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.message, required this.status, this.onRetry});

  final ChatMessage message;

  /// Null for a message of the other side.
  final OutgoingStatus? status;

  /// Set for a failed message while the chat is open.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final z = ZangarColors.of(context);
    final text = Theme.of(context).textTheme;
    final own = status != null;
    final ink = own ? z.onPrimary : z.ink;
    const big = Radius.circular(18);
    const small = Radius.circular(6);
    return Align(
      alignment: own ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: own ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: own ? z.primary : z.card,
                    border: own ? null : Border.all(color: z.outline),
                    borderRadius: BorderRadius.only(
                      topLeft: big,
                      topRight: big,
                      bottomLeft: own ? big : small,
                      bottomRight: own ? small : big,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 10,
                      children: [
                        Text(message.body, style: text.bodyLarge?.copyWith(color: ink)),
                        Text(
                          _time(message.createdAt),
                          style: text.bodySmall?.copyWith(fontSize: 11.5, color: own ? ink.withValues(alpha: 0.8) : z.muted),
                        ),
                      ],
                    ),
                  ),
                ),
                if (own) _Status(status: status!, onRetry: onRetry),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.status, required this.onRetry});

  final OutgoingStatus status;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = ChatStrings.of(context);
    final z = ZangarColors.of(context);
    final failed = status == OutgoingStatus.failed;
    final color = failed ? z.danger : (status == OutgoingStatus.read ? z.primary : z.muted);
    final icon = switch (status) {
      OutgoingStatus.sending => Icons.schedule,
      OutgoingStatus.sent => Icons.check,
      OutgoingStatus.delivered || OutgoingStatus.read => Icons.done_all,
      OutgoingStatus.failed => Icons.error_outline,
    };
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12, color: color);
    final line = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(child: Text(s.status(status), style: style)),
        if (failed && onRetry != null)
          Flexible(child: Text(' · ${s['retry']}', style: style?.copyWith(fontWeight: FontWeight.w700))),
      ],
    );
    if (!failed || onRetry == null) return Padding(padding: const EdgeInsets.only(top: 3), child: line);
    return InkWell(
      key: const Key('chat-retry'),
      onTap: onRetry,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: ZSpace.minTarget),
        child: Align(widthFactor: 1, child: line),
      ),
    );
  }
}
