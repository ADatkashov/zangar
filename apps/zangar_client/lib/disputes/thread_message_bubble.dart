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
    final z = ZV31.of(context);
    final author = message.mine
        ? s['thYou']
        : message.authorRole == 'pro'
        ? s['thMaster']
        : message.authorRole == 'business'
        ? s['thBusiness']
        : s['thSupport'];
    final viewer = [
      for (final p in message.photos)
        ViewerPhoto(id: p.id, caption: author, load: () => ctl.photoUrl(p.id)),
    ];
    final bubble = Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: message.mine ? z.primarySoft : (grouped ? z.surfaceAlt : z.surface),
        borderRadius: BorderRadius.circular(z.radiusControl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message.body, style: ZV31Text.body.copyWith(color: message.mine ? z.onPrimarySoft : z.ink)),
          if (message.photos.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < message.photos.length; i++)
                  SizedBox(
                    width: 72,
                    height: 72,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(z.radiusThumb),
                      child: RemotePhoto(
                        key: ValueKey('thread-photo-${message.photos[i].id}'),
                        cacheKey: 'thread-${message.id}-${message.photos[i].id}',
                        load: () => ctl.photoUrl(message.photos[i].id),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => PhotoViewer(photos: viewer, start: i)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Text('$author · ${dateTimeText(s, message.createdAt)}', style: ZV31Text.caption.copyWith(color: message.mine ? z.onPrimarySoft : z.inkMuted)),
        ],
      ),
    );
    return Semantics(
      container: true,
      label: '$author, ${dateTimeText(s, message.createdAt)}${message.body.isEmpty ? '' : ': ${message.body}'}',
      excludeSemantics: true,
      child: Padding(
        padding: inset ? const EdgeInsets.fromLTRB(20, 8, 20, 0) : const EdgeInsets.only(top: 8),
        child: Align(
          alignment: message.mine ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 300), child: bubble),
        ),
      ),
    );
  }
}
