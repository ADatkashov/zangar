import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../models/message.dart';
import '../strings.dart';
import 'chat_header.dart';
import 'unread_badge.dart';

/// `V3/AppBar` Back: the arrow and the centred name. Built here because the shared bar takes no key for its arrow.
class SoftHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  const SoftHeaderBar({super.key, required this.name});

  final String name;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Row(
            children: [
              ZV31IconButton(
                key: const Key('chat-back'),
                glyph: ZV31Glyph.arrowLeft,
                label: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    name,
                    key: const Key('chat-title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: ZV31Text.subtitle.copyWith(color: z.ink),
                  ),
                ),
              ),
              const SizedBox(width: 52),
            ],
          ),
        ),
      ),
    );
  }
}

/// The order number under the header.
class SoftOrderLine extends StatelessWidget {
  const SoftOrderLine({super.key, required this.number});

  final String number;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
    child: Text(
      ChatStrings.of(context).orderLine(number),
      key: const Key('chat-subtitle'),
      textAlign: TextAlign.center,
      style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted),
    ),
  );
}

/// The shared soft bubble; what happened to an own message is its meta line, and a failed one is tapped to retry.
class SoftMessageBubble extends StatelessWidget {
  const SoftMessageBubble({super.key, required this.message, required this.status, this.onRetry});

  final ChatMessage message;

  /// Null for a message of the other side.
  final OutgoingStatus? status;
  final VoidCallback? onRetry;

  String _meta(ChatStrings s) {
    final at = message.createdAt;
    final time = '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return switch (status) {
      null => time,
      OutgoingStatus.failed => onRetry == null ? s.status(OutgoingStatus.failed) : s['tapRetry'],
      final sent => '$time · ${s.status(sent)}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final bubble = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: ZV31ChatBubble(
        text: message.body,
        meta: _meta(ChatStrings.of(context)),
        own: status != null,
        style: ZV31BubbleStyle.soft,
      ),
    );
    if (status != OutgoingStatus.failed || onRetry == null) return bubble;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(key: const Key('chat-retry'), onTap: onRetry, child: bubble),
      ),
    );
  }
}

/// Why nothing can be written: a tinted box with the lock in the primary colour.
class SoftClosedFooter extends StatelessWidget {
  const SoftClosedFooter({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return SafeArea(
      key: const Key('chat-closed'),
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
        child: Row(
          children: [
            ZV31Icon(ZV31Glyph.lock, size: 20, color: z.primary),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: ZV31Text.captionStrong.copyWith(color: z.ink))),
          ],
        ),
      ),
    );
  }
}

/// The flat row of the order screen: avatar, name and «Чат»; the unread counter sits on the avatar.
class SoftChatEntryRow extends StatelessWidget {
  const SoftChatEntryRow({super.key, required this.header, required this.fallbackName, required this.unread, required this.onTap, this.subtitle});

  final ChatHeader header;
  final String fallbackName;
  final String? subtitle;
  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final words = header.name.split(' ').where((w) => w.isNotEmpty).take(2);
    final initials = words.map((w) => w.characters.first.toUpperCase()).join();
    return Material(
      type: MaterialType.transparency,
      child: ZV31ListRow(
        key: const Key('chat-entry'),
        title: header.name.isEmpty ? fallbackName : header.name,
        subtitle: subtitle,
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            ExcludeSemantics(child: ZV31Avatar(initials: initials)),
            if (unread > 0) PositionedDirectional(top: -6, end: -8, child: UnreadBadge(count: unread)),
          ],
        ),
        trailing: ChatStrings.of(context)['chat'],
        onTap: onTap,
      ),
    );
  }
}
