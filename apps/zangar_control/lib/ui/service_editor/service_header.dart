import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../phone_queue.dart' show phoneQueue;

/// Back and the page title of the service form.
class ServiceEditorHeader extends StatelessWidget {
  const ServiceEditorHeader({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    // The phone frame (9646:433978) centres the title and draws no rule under it.
    final phone = phoneQueue(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: z.surface,
        border: phone ? null : Border(bottom: BorderSide(color: z.divider)),
      ),
      child: Row(
        children: [
          IconButton(key: const Key('se-back'), icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).maybePop(false)),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              title,
              key: const Key('se-title-text'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: phone ? TextAlign.center : TextAlign.start,
              style: (phone ? ZV31Text.subtitle : ZV31Text.title).copyWith(color: z.ink),
            ),
          ),
          if (phone) const SizedBox(width: 52),
        ],
      ),
    );
  }
}

/// Two fields side by side, stacked when there is no room.
Widget fieldPair(Widget first, Widget second) => LayoutBuilder(
  builder: (context, box) => box.maxWidth >= 520
      ? Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 12),
            Expanded(child: second),
          ],
        )
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [first, second]),
);
