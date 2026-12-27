import 'package:material_ui/material_ui.dart';

import 'strings.dart';

/// The «⋯» action of ref 53: switches day view / week grid (ref 65) and reloads.
class ActivityMenu extends StatelessWidget {
  const ActivityMenu({super.key, required this.grid, required this.onToggle, required this.onRefresh});
  final bool grid;
  final VoidCallback onToggle;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return PopupMenuButton<VoidCallback>(
      key: const Key('activity-menu'),
      icon: const Icon(Icons.more_horiz, color: Colors.white),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        PopupMenuItem(
          key: const Key('activity-toggle-view'),
          value: onToggle,
          child: Text(s[grid ? 'activityViewDay' : 'activityViewGrid']),
        ),
        PopupMenuItem(
          key: const Key('refresh-activity'),
          value: onRefresh,
          enabled: onRefresh != null,
          child: Text(s['refresh']),
        ),
      ],
    );
  }
}
