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

/// Entry points of the platform settings screens (slots 112, 115, 117).
class PlatformSettingsCard extends StatelessWidget {
  const PlatformSettingsCard({super.key, required this.api});
  final PlatformSettingsApi api;

  @override
  Widget build(BuildContext context) => v31Scope(_view);

  Widget _view(BuildContext context) {
    final p = PsStrings.of(context);
    final z = ZV31.of(context);
    Widget tile(String key, IconData icon, Widget Function() screen) => V31ListRow(
      key: Key('set-open-$key'),
      leading: V31IconTile(icon),
      title: p[key],
      trailing: Icon(Icons.chevron_right, size: 20, color: z.inkMuted),
      onTap: () {
        final page = SettingsChrome.around(context, screen());
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
      },
    );
    return V31Card(
      key: const Key('set-platform-card'),
      title: p['title'],
      children: [
        tile('notifications', Icons.notifications_outlined, () => NotificationSettingsScreen(api: api)),
        if (AccessScope.can(context, Perm.ordersRead))
          tile('orderPolicy', Icons.schedule_outlined, () => OrderPolicyScreen(api: api)),
        tile('integrations', Icons.link, () => IntegrationsScreen(api: api)),
        tile('maintenance', Icons.build_outlined, () => MaintenanceScreen(api: api)),
      ],
    );
  }
}
