import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import 'biz_colors.dart';
import 'strings.dart';

enum DisputeTab { details, thread, files, resolution }

class DisputeTabs extends StatelessWidget {
  const DisputeTabs({super.key, required this.current, required this.messageCount, required this.photoCount, required this.onSelect});

  final DisputeTab current;
  final int? messageCount;
  final int? photoCount;
  final ValueChanged<DisputeTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    Widget pill(DisputeTab tab, String label, Key key, {String? badge}) {
      final selected = current == tab;
      return Padding(
        padding: const EdgeInsets.only(right: ZSpace.sm),
        child: Material(
          color: selected ? BizColors.brand : colors.card,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            key: key,
            borderRadius: BorderRadius.circular(999),
            onTap: () => onSelect(tab),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(color: selected ? Colors.white : colors.ink, fontWeight: FontWeight.w700),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: ZSpace.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: selected ? Colors.white.withValues(alpha: 0.28) : colors.skeleton,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badge,
                        style: theme.textTheme.bodySmall?.copyWith(color: selected ? Colors.white : colors.muted, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          pill(DisputeTab.details, s['disputeTabDetails'], const Key('dispute-tab-details')),
          pill(DisputeTab.thread, s['disputeTabThread'], const Key('dispute-tab-thread'), badge: messageCount == null ? null : '$messageCount'),
          pill(DisputeTab.files, s['disputeTabFiles'], const Key('dispute-tab-files'), badge: photoCount == null ? null : '$photoCount'),
          pill(DisputeTab.resolution, s['disputeTabResolution'], const Key('dispute-tab-resolution')),
        ],
      ),
    );
  }
}
