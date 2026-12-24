import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../marketing/consent_screen.dart';
import '../ui/strings.dart';
import 'account_widgets.dart';

/// Settings → Notifications: manages what is sent. The list of received notifications is opened by the profile bell.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    void push(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    final hasPush = PushSettingsScreen.available();
    return AccountPage(
      listKey: const Key('notification-settings'),
      title: s['notifications'],
      backLabel: s['detailsBack'],
      children: [
        AccountCard(children: [
          if (hasPush)
            AccountRow(
              key: const Key('settings-notification-settings'),
              icon: Icons.notifications_active_outlined,
              label: s['accPushRow'],
              onTap: () => push(PushSettingsScreen(service: PushService.active!, languageCode: s.lang)),
            ),
          AccountRow(key: const Key('settings-marketing'), icon: Icons.campaign_outlined, label: s['mktRow'], onTap: () => push(MarketingConsentScreen(api: consentApiOf(context)))),
        ]),
        if (!hasPush)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(s['accPushMissing'], key: const Key('push-unavailable'), style: zHomeText(size: 13, color: c.hint, height: 1.4)),
          ),
      ],
    );
  }
}
