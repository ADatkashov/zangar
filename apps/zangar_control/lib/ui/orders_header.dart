import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../shell/shell_layout.dart';
import 'localization/wire_strings.dart';
import 'strings.dart';

/// In-page header of the monitoring screen (reference ref-164: title + subtitle). On the compact shell the AppBar
/// already carries the section title, so only the subtitle is shown, wrapping to two lines.
class OrdersHeader extends StatelessWidget {
  const OrdersHeader({super.key, this.onRefresh, this.updatedAt, this.actions = const []});

  /// Reloads the list from the server; the button is shown when set.
  final VoidCallback? onRefresh;

  /// When the shown list was loaded (ref-164 "Updated today 14:28").
  final DateTime? updatedAt;

  /// Extra controls beside the refresh button (the list / map switch).
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final compact = isShellCompact(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        ZSpace.md,
        compact ? ZSpace.sm : ZSpace.md,
        ZSpace.md,
        0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!compact && !ShellTitle.above(context))
                  Text(
                    s['ordMonitorTitle'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                Text(
                  s['ordMonitorSub'],
                  key: const Key('orders-subtitle'),
                  maxLines: sectionSubtitleLines(context),
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyMedium?.copyWith(
                    color: ZangarColors.of(context).muted,
                  ),
                ),
              ],
            ),
          ),
          if (updatedAt != null && MediaQuery.sizeOf(context).width >= 900)
            Padding(
              padding: const EdgeInsets.only(right: ZSpace.sm, top: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 8, color: ZangarColors.of(context).success.fg),
                  const SizedBox(width: 6),
                  Text(
                    WireStrings.of(context).count(
                      'ordUpdated',
                      '${updatedAt!.hour.toString().padLeft(2, '0')}:${updatedAt!.minute.toString().padLeft(2, '0')}',
                    ),
                    key: const Key('orders-updated'),
                    style: t.bodySmall?.copyWith(color: ZangarColors.of(context).muted),
                  ),
                ],
              ),
            ),
          ...actions,
          if (onRefresh != null)
            IconButton(
              key: const Key('orders-refresh'),
              tooltip: s['ordRefresh'],
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
    );
  }
}
