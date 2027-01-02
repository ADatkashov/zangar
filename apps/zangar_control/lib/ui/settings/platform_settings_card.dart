import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../../admin/access.dart';
import '../../admin/access_scope.dart';
import '../../settings/platform_settings_api.dart';
import '../localization/platform_settings_loc.dart';
import 'integrations_screen.dart';
import 'maintenance_screen.dart';
import 'order_policy_screen.dart';
import 'notification_settings_screen.dart';
import 'settings_common.dart';
import 'v31_parts.dart';

typedef PlatformEntry = ({String key, IconData icon, String title, Widget Function() screen});

/// The platform settings screens the operator may open (slots 110, 112, 115, 117), in the order of frame 9615:422282.
List<PlatformEntry> platformEntries(BuildContext context, PlatformSettingsApi api) {
  final p = PsStrings.of(context);
  PlatformEntry entry(String key, IconData icon, Widget Function() screen) => (key: key, icon: icon, title: p[key], screen: screen);
  return [
    entry('notifications', Icons.notifications_outlined, () => NotificationSettingsScreen(api: api)),
    entry('integrations', Icons.link, () => IntegrationsScreen(api: api)),
    entry('maintenance', Icons.build_outlined, () => MaintenanceScreen(api: api)),
    if (AccessScope.can(context, Perm.ordersRead)) entry('orderPolicy', Icons.schedule_outlined, () => OrderPolicyScreen(api: api)),
  ];
}

void _open(BuildContext context, Widget Function() screen) {
  final page = SettingsChrome.around(context, screen());
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

/// A flat phone row that opens a pushed settings page over the shell.
class SettingsNavRow extends StatelessWidget {
  const SettingsNavRow({super.key, required this.title, required this.screen});
  final String title;
  final Widget Function() screen;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: V31ListRow(
      title: title,
      trailing: ZV31Icon(ZV31Glyph.chevronRight, size: 20, color: ZV31.of(context).inkMuted),
      onTap: () => _open(context, screen),
    ),
  );
}

/// Entry points of the platform settings screens on a wide window.
class PlatformSettingsCard extends StatelessWidget {
  const PlatformSettingsCard({super.key, required this.api});
  final PlatformSettingsApi api;

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final z = ZV31.of(context);
    return V31Card(
      key: const Key('set-platform-card'),
      title: PsStrings.of(context)['title'],
      children: [
        for (final entry in platformEntries(context, api))
          V31ListRow(
            key: Key('set-open-${entry.key}'),
            leading: V31IconTile(entry.icon),
            title: entry.title,
            trailing: Icon(Icons.chevron_right, size: 20, color: z.inkMuted),
            onTap: () => _open(context, entry.screen),
          ),
      ],
    );
  }
}
