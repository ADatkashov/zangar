import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/order_photos.dart';
import '../orders/orders_widgets.dart';
import '../ui/strings.dart';
import '../ui/strings_booking.dart' show formatTime;
import 'thread_controller.dart';
import 'threads_api.dart';

/// The time of a message: the clock today, the date and the clock before that.
String threadTimeText(Strings s, DateTime at) => DateUtils.isSameDay(at, CityTime.now()) ? formatTime(at) : dateTimeText(s, at);

/// A message of a dispute or support thread as the shared V3.1 bubble; own photos sit inside it.
class ThreadMessageBubble extends StatelessWidget {
  const ThreadMessageBubble({super.key, required this.message, required this.ctl, this.inset = true});
  final ThreadMessage message;
  final ThreadController ctl;

  /// Horizontal page inset (false where the parent already insets).
  final bool inset;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final author = message.mine
        ? s['thYou']
        : message.authorRole == 'pro'
        ? s['thMaster']
        : message.authorRole == 'business'
        ? s['thBusiness']
        : s['thSupport'];
    return Padding(
      padding: inset ? const EdgeInsets.fromLTRB(20, 8, 20, 0) : const EdgeInsets.only(top: 8),
      child: ZV31ChatBubble(
        text: message.body,
        meta: '$author · ${threadTimeText(s, message.createdAt)}',
        own: message.mine,
        style: ZV31BubbleStyle.soft,
        attachments: message.photos.isEmpty ? null : _photos(context, author),
      ),
    );
  }

  Widget _photos(BuildContext context, String author) {
    final viewer = [
      for (final p in message.photos)
        ViewerPhoto(id: p.id, caption: author, load: () => ctl.photoUrl(p.id)),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < message.photos.length; i++)
            SizedBox(
              width: 72,
              height: 72,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(ZV31.of(context).radiusThumb),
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
    );
  }
}
