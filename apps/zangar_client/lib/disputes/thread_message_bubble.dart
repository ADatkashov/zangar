import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/order_photos.dart';
import '../orders/orders_widgets.dart';
import '../ui/strings.dart';
import 'thread_controller.dart';
import 'threads_api.dart';

class ThreadMessageBubble extends StatelessWidget {
  const ThreadMessageBubble({
    super.key,
    required this.message,
    required this.ctl,
    this.inset = true,
    this.grouped = false,
  });
  final ThreadMessage message;
  final ThreadController ctl;

  /// Horizontal page inset (false inside the grouped correspondence card, ref 44).
  final bool inset;

  /// Inside the grouped card: other participants' bubbles take the field fill.
  final bool grouped;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final author = message.mine
        ? s['thYou']
        : message.authorRole == 'pro'
        ? s['thMaster']
        : message.authorRole == 'business'
        ? s['thBusiness']
        : s['thSupport'];
    final otherIcon = message.authorRole == 'pro'
        ? Icons.person_rounded
        : message.authorRole == 'business'
        ? Icons.storefront_rounded
        : Icons.support_agent_rounded;
    final viewer = [
      for (final p in message.photos)
        ViewerPhoto(id: p.id, caption: author, load: () => ctl.photoUrl(p.id)),
    ];
    final bubble = Container(
      padding: EdgeInsets.all(u(24)),
      decoration: BoxDecoration(
        color: message.mine ? c.accentSoft : (grouped ? c.field : c.card),
        borderRadius: BorderRadius.circular(u(32)),
        border: message.mine || grouped
            ? null
            : Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message.body,
            style: zHomeText(size: u(30), color: c.ink, height: 1.35),
          ),
          if (message.photos.isNotEmpty) ...[
            SizedBox(height: u(16)),
            Wrap(
              spacing: u(12),
              runSpacing: u(12),
              children: [
                for (var i = 0; i < message.photos.length; i++)
                  SizedBox(
                    width: u(150),
                    height: u(150),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(u(24)),
                      child: RemotePhoto(
                        key: ValueKey('thread-photo-${message.photos[i].id}'),
                        cacheKey:
                            'thread-${message.id}-${message.photos[i].id}',
                        load: () => ctl.photoUrl(message.photos[i].id),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            fullscreenDialog: true,
                            builder: (_) =>
                                PhotoViewer(photos: viewer, start: i),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
    return Semantics(
      container: true,
      label:
          '$author, ${dateTimeText(s, message.createdAt)}${message.body.isEmpty ? '' : ': ${message.body}'}',
      excludeSemantics: true,
      child: Padding(
        padding: inset
            ? EdgeInsets.fromLTRB(u(45), u(18), u(45), 0)
            : EdgeInsets.only(top: u(18)),
        child: Align(
          alignment: message.mine
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: u(640)),
            child: Column(
              crossAxisAlignment: message.mine
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!message.mine) ...[
                      Container(
                        width: u(76),
                        height: u(76),
                        decoration: BoxDecoration(
                          color: c.tile,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(otherIcon, color: c.accent, size: u(42)),
                      ),
                      SizedBox(width: u(16)),
                    ],
                    Flexible(
                      child: Text(
                        author,
                        style: zHomeText(
                          size: u(26),
                          weight: FontWeight.w800,
                          color: c.ink,
                        ),
                      ),
                    ),
                    SizedBox(width: u(12)),
                    Text(
                      dateTimeText(s, message.createdAt),
                      style: zHomeText(size: u(24), color: c.hint),
                    ),
                  ],
                ),
                SizedBox(height: u(8)),
                bubble,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
