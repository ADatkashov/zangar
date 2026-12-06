import 'package:material_ui/material_ui.dart';

import '../ui/strings.dart';
import '../ui/theme.dart';
import 'notifications_screen.dart';
import 'scope.dart';

class ShellHeader extends StatelessWidget {
  const ShellHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        Text(
          'ZANGAR',
          style: t.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: z.primary,
            letterSpacing: 0.5,
          ),
          textScaler: TextScaler.noScaling,
        ),
        const SizedBox(width: ZSpace.md),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: ZSpace.md,
                vertical: ZSpace.sm,
              ),
              decoration: BoxDecoration(
                color: z.skeleton,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_on_outlined, size: 18, color: z.primary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      s['city'],
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ListenableBuilder(
          listenable: ShellScope.of(context).notifications,
          builder: (context, _) {
            final unread = ShellScope.of(context).notifications.unread;
            return IconButton(
              key: const Key('open-notifications'),
              tooltip: s['notifications'],
              constraints: const BoxConstraints(
                minWidth: ZSpace.minTarget,
                minHeight: ZSpace.minTarget,
              ),
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: const Icon(Icons.notifications_none),
              ),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const NotificationsScreen(),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
