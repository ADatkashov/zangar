import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import '../shell/app_settings.dart';
import '../shell/workspace_switch_button.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'hours_screen.dart';
import 'reviews_screen.dart';
import 'salon_screen.dart';
import 'services_screen.dart';
import 'settings_screen.dart';

class MoreTab extends StatelessWidget {
  const MoreTab({super.key, required this.api, required this.settings, required this.onSignOut});
  final BeautyApi api;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    void open(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    Widget menu(String key, IconData icon, Widget screen) =>
        BeautyRow(key: Key('more-$key'), icon: icon, title: s[key], onTap: () => open(screen));
    return BeautyPage(
      title: s['navMore'],
      body: BeautyList(children: [
        // A salon that fails to load still leaves the menu, the switcher and sign-out usable.
        _SalonCard(api: api),
        BeautyRows(children: [
          menu('services', Icons.content_cut, ServicesScreen(api: api)),
          menu('salon', Icons.storefront_outlined, SalonScreen(api: api)),
          menu('hours', Icons.schedule, HoursScreen(api: api)),
          menu('reviews', Icons.star_outline, ReviewsScreen(api: api)),
          menu('settings', Icons.settings_outlined, SettingsScreen(settings: settings)),
        ]),
        OutlinedButton(key: const Key('beauty-sign-out'), onPressed: onSignOut, child: Text(s['signOut'])),
      ]),
    );
  }
}

class _SalonCard extends StatefulWidget {
  const _SalonCard({required this.api});
  final BeautyApi api;

  @override
  State<_SalonCard> createState() => _SalonCardState();
}

class _SalonCardState extends State<_SalonCard> {
  late final Future<Salon?> _salon = widget.api.salon().then<Salon?>((s) => s).catchError((Object _) => null);

  @override
  Widget build(BuildContext context) => FutureBuilder<Salon?>(
        future: _salon,
        builder: (context, snapshot) {
          final salon = snapshot.data;
          // Without the salon card the switcher is still offered.
          if (salon == null) return const WorkspaceSwitchButton();
          final workspaces = WorkspaceScope.switchable(context);
          return BeautyRows(children: [
            BeautyRow(
              icon: Icons.storefront_outlined,
              title: salon.name,
              subtitle: 'Beauty · ${cityName(BeautyStrings.of(context), salon.city)}',
              trailing: workspaces == null
                  ? null
                  : TextButton(
                      key: const Key('switch-workspace'),
                      onPressed: () => showWorkspaceSwitcher(context, workspaces),
                      child: Text(BeautyStrings.of(context)['change']),
                    ),
            ),
          ]);
        },
      );
}
