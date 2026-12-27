import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../strings.dart';
import 'initials_avatar.dart';

/// What the app knows about the order and the other person. Only values the API returned.
class ChatHeader {
  const ChatHeader({this.name = '', this.orderNumber = '', this.status = ''});

  final String name;
  final String orderNumber;

  /// The order status, already in the app language.
  final String status;
}

/// Back, the counterpart, the order number and its status.
class ChatHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  const ChatHeaderBar({super.key, required this.header, required this.fallbackName});

  final ChatHeader header;
  final String fallbackName;

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    final s = ChatStrings.of(context);
    final z = ZangarColors.of(context);
    final text = Theme.of(context).textTheme;
    final name = header.name.isEmpty ? fallbackName : header.name;
    final order = [
      if (header.orderNumber.isNotEmpty) s.orderNumber(header.orderNumber),
      if (header.status.isNotEmpty) header.status,
    ].join(' · ');
    return AppBar(
      toolbarHeight: preferredSize.height,
      backgroundColor: z.card,
      leading: BackButton(key: const Key('chat-back'), color: z.ink),
      titleSpacing: 0,
      shape: Border(bottom: BorderSide(color: z.outline)),
      title: Semantics(
        header: true,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Row(
            children: [
              InitialsAvatar(name: header.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      key: const Key('chat-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    if (order.isNotEmpty)
                      Text(
                        order,
                        key: const Key('chat-subtitle'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: z.muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}
