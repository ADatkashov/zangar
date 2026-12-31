import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/order_photos.dart';
import '../orders/orders_widgets.dart';
import '../ui/strings.dart';
import 'thread_controller.dart';
import 'threads_api.dart';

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

BoxDecoration _card(ZHomeColors c, double u) => BoxDecoration(
  color: c.card,
  borderRadius: BorderRadius.circular(u * 36),
  border: Border.all(color: c.cardBorder),
);

/// Ref 26 body: the description card (text + creation photos, «+N») and the messages card
/// (transcript rows). The creation message duplicates the description, so when its body equals it the row
/// yields to the description card and only its photos are shown there.
class DisputeTranscript extends StatelessWidget {
  const DisputeTranscript({
    super.key,
    required this.ctl,
    this.description,
    this.reason,
  });
  final ThreadController ctl;
  final String? description;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final msgs = ctl.messages;
    final first = msgs.isEmpty ? null : msgs.first;
    final hoist =
        first != null &&
        description != null &&
        first.body == description &&
        first.mine;
    final rows = hoist ? msgs.skip(1).toList() : msgs;
    final hasDescription = description != null && description!.isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(40), u(28), u(40), 0),
      child: Column(
        children: [
          if (hasDescription)
            Container(
              key: const Key('dispute-description'),
              width: double.infinity,
              padding: EdgeInsets.all(u(28)),
              decoration: _card(c, u(1)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s['thDisputeDescription'],
                    style: zHomeText(
                      size: u(36),
                      weight: FontWeight.w800,
                      color: c.ink,
                    ),
                  ),
                  if (reason != null) ...[
                    SizedBox(height: u(6)),
                    Text(
                      s['thDisputeReason'].replaceAll('{r}', reason!),
                      key: const Key('dispute-reason'),
                      style: zHomeText(size: u(26), color: c.hint),
                    ),
                  ],
                  SizedBox(height: u(16)),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(u(24)),
                    decoration: BoxDecoration(
                      color: c.field,
                      borderRadius: BorderRadius.circular(u(28)),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Text(
                      description!,
                      style: zHomeText(size: u(30), color: c.ink, height: 1.35),
                    ),
                  ),
                  if (hoist && first.photos.isNotEmpty) ...[
                    SizedBox(height: u(20)),
                    _PhotoStrip(message: first, ctl: ctl),
                  ],
                ],
              ),
            ),
          SizedBox(height: u(24)),
          Container(
            key: const Key('dispute-messages'),
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(u(28), u(28), u(28), u(8)),
            decoration: _card(c, u(1)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s['thMessages'],
                  style: zHomeText(
                    size: u(36),
                    weight: FontWeight.w800,
                    color: c.ink,
                  ),
                ),
                if (rows.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: u(20)),
                    child: Text(
                      s['thNoMessages'],
                      key: const Key('thread-empty'),
                      style: zHomeText(size: u(28), color: c.hint),
                    ),
                  ),
                for (final m in rows)
                  _TranscriptRow(
                    key: Key('thread-message-${m.id}'),
                    message: m,
                    ctl: ctl,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

List<ViewerPhoto> _viewer(ThreadMessage m, ThreadController ctl, String who) => [
  for (final p in m.photos)
    ViewerPhoto(id: p.id, caption: who, load: () => ctl.photoUrl(p.id)),
];

/// Up to three thumbnails and a «+N» tile for the rest; every tile opens the full-screen viewer.
class _PhotoStrip extends StatelessWidget {
  const _PhotoStrip({required this.message, required this.ctl});
  final ThreadMessage message;
  final ThreadController ctl;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final photos = message.photos;
    final viewer = _viewer(message, ctl, s['thYou']);
    void open(int i) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PhotoViewer(photos: viewer, start: i),
      ),
    );
    final shown = photos.length > 4 ? 3 : photos.length;
    final extra = photos.length - shown;
    return SizedBox(
      height: u(150),
      child: Row(
        children: [
          for (var i = 0; i < shown; i++) ...[
            if (i > 0) SizedBox(width: u(12)),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(u(24)),
                child: RemotePhoto(
                  key: ValueKey('thread-photo-${photos[i].id}'),
                  cacheKey: 'thread-${message.id}-${photos[i].id}',
                  load: () => ctl.photoUrl(photos[i].id),
                  onTap: () => open(i),
                ),
              ),
            ),
          ],
          if (extra > 0) ...[
            SizedBox(width: u(12)),
            Expanded(
              child: Semantics(
                button: true,
                label: '+$extra',
                child: InkWell(
                  key: const Key('dispute-photos-more'),
                  borderRadius: BorderRadius.circular(u(24)),
                  onTap: () => open(shown),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.tile,
                      borderRadius: BorderRadius.circular(u(24)),
                    ),
                    child: Text(
                      '+$extra',
                      style: zHomeText(
                        size: u(38),
                        weight: FontWeight.w600,
                        color: c.accent,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One transcript row (ref 26): avatar, name (+ role label for the specialist), time at the right,
/// the text in a full-width soft bubble. No profile photos exist in the thread contract, so the avatar
/// is the neutral role icon.
class _TranscriptRow extends StatelessWidget {
  const _TranscriptRow({super.key, required this.message, required this.ctl});
  final ThreadMessage message;
  final ThreadController ctl;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final pro = message.authorRole == 'pro';
    final name = message.mine
        ? s['thYou']
        : pro
        ? s['thMaster']
        : message.authorRole == 'business'
        ? s['thBusiness']
        : s['thSupport'];
    final icon = message.mine || pro
        ? Icons.person_rounded
        : message.authorRole == 'business'
        ? Icons.storefront_rounded
        : Icons.support_agent_rounded;
    final time = dateTimeText(s, message.createdAt);
    return Semantics(
      container: true,
      label: '$name, $time${message.body.isEmpty ? '' : ': ${message.body}'}',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: u(18)),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.cardBorder)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: u(76),
              height: u(76),
              decoration: BoxDecoration(color: c.tile, shape: BoxShape.circle),
              child: Icon(icon, color: c.accent, size: u(42)),
            ),
            SizedBox(width: u(20)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: zHomeText(
                            size: u(30),
                            weight: FontWeight.w800,
                            color: c.ink,
                          ),
                        ),
                      ),
                      Text(
                        time,
                        style: zHomeText(size: u(24), color: c.hint),
                      ),
                    ],
                  ),
                  SizedBox(height: u(8)),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: u(24),
                      vertical: u(16),
                    ),
                    decoration: BoxDecoration(
                      color: c.field,
                      borderRadius: BorderRadius.circular(u(28)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (message.body.isNotEmpty)
                          Text(
                            message.body,
                            style: zHomeText(
                              size: u(28),
                              color: c.ink,
                              height: 1.35,
                            ),
                          ),
                        if (message.photos.isNotEmpty) ...[
                          SizedBox(height: u(12)),
                          _PhotoStrip(message: message, ctl: ctl),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
