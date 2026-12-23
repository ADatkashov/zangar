import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'strings.dart';

/// One message bubble of a support thread (ref 030).
class SupportBubble extends StatelessWidget {
  const SupportBubble({
    super.key,
    required this.isClient,
    required this.name,
    required this.time,
    required this.body,
    this.first = false,
  });
  final bool isClient;
  final String name;
  final DateTime time;
  final String body;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final z = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: isClient
                ? const Color(0xFF7939E4).withValues(alpha: 0.14)
                : const Color(0xFF7939E4),
            child: Icon(
              isClient ? Icons.person_outline : Icons.support_agent_outlined,
              size: 18,
              color: isClient ? const Color(0xFF7939E4) : Colors.white,
            ),
          ),
          const SizedBox(width: ZSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: t.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      formatWhen(s.lang, time),
                      style: t.bodySmall?.copyWith(color: z.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(ZSpace.sm),
                  decoration: BoxDecoration(
                    color: isClient
                        ? const Color(0xFF7939E4).withValues(alpha: 0.08)
                        : z.card,
                    border: Border.all(color: z.outline.withValues(alpha: 0.6)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    body,
                    key: first ? const Key('support-message') : null,
                    style: t.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
