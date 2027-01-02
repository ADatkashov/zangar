import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../shell/app_settings.dart';
import '../shell/app_settings_screen.dart';
import 'alerts/push_section.dart';
import 'beauty_kit.dart';
import 'beauty_strings.dart';

/// The app's settings (BZ-V3-132) as opened from the salon: its push row leads to the salon's notifications, support
/// answers for the salon, and a marketing consent given here carries the salon's city.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings, required this.onSignOut, this.push, this.api});
  final PushService? push;

  /// The salon this account manages: its city goes with a marketing consent given here.
  final BeautyApi? api;
  final AppSettings settings;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final salonPush = push;
    final salon = api;
    final on = salonPush != null && salonPush.status != PushStatus.disabled && salonPush.status != PushStatus.idle;
    return AppSettingsScreen(
      settings: settings,
      onSignOut: onSignOut,
      openPush: on
          ? (context) => Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => SalonPushScreen(push: salonPush)))
          : null,
      openSupport: (context) => showDialog<void>(
        context: context,
        builder: (context) {
          final s = BeautyStrings.of(context);
          return AlertDialog(
            content: Text(s['noSupportChat'], key: const Key('support-body')),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(MaterialLocalizations.of(context).closeButtonLabel)),
            ],
          );
        },
      ),
      membership: salon == null ? null : () async => MarketingMembership('beauty', (await salon.salon()).city),
    );
  }
}

/// The salon's push switch, and the phone's own notification settings where the build has them.
class SalonPushScreen extends StatelessWidget {
  const SalonPushScreen({super.key, required this.push});
  final PushService push;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['notifications'],
      body: BeautyList(children: [
        BeautyPushSection(push: push),
        if (PushSettingsScreen.available())
          ZV31ListRow(
            key: const Key('open-device-push'),
            icon: ZV31Glyph.bell,
            title: pushSettingsTitle(s.lang),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => PushSettingsScreen(service: PushService.active!, languageCode: s.lang))),
          ),
      ]),
    );
  }
}
