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

/// Entry points of the platform settings screens (slots 112, 115, 117).
class PlatformSettingsCard extends StatelessWidget {
  const PlatformSettingsCard({super.key, required this.api});
  final PlatformSettingsApi api;

  @override
  Widget build(BuildContext context) {
    final p = PsStrings.of(context);
    Widget tile(String key, IconData icon, Widget Function() screen) =>
        ListTile(
          key: Key('set-open-$key'),
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(p[key]),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => screen())),
        );
    return ZCard(
      key: const Key('set-platform-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(p['title'], style: Theme.of(context).textTheme.titleMedium),
          tile(
            'notifications',
            Icons.notifications_outlined,
            () => NotificationSettingsScreen(api: api),
          ),
          if (AccessScope.can(context, Perm.ordersRead))
            tile('orderPolicy', Icons.schedule_outlined, () => OrderPolicyScreen(api: api)),
          tile('integrations', Icons.link, () => IntegrationsScreen(api: api)),
          tile(
            'maintenance',
            Icons.build_outlined,
            () => MaintenanceScreen(api: api),
          ),
        ],
      ),
    );
  }
}
