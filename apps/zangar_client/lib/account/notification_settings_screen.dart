import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_push/zangar_push.dart';

import '../marketing/consent_screen.dart';
import '../ui/strings.dart';
import 'account_widgets.dart';

/// Settings → Notifications (V3.1 127:104407): manages what is sent. The list of received notifications is opened by
/// the profile bell. The push choice lives in the shared push screen, so the row opens it instead of a switch.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    void push(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    final hasPush = PushSettingsScreen.available();
    return AccountPage(
      listKey: const Key('notification-settings'),
      title: s['notifications'],
      backLabel: s['detailsBack'],
      children: [
        AccountTheme(
          builder: (context) {
            final z = ZV31.of(context);
            return Material(
              type: MaterialType.transparency,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (hasPush)
                  ZV31ListRow(
                    key: const Key('settings-notification-settings'),
                    title: s['accPushRow'],
                    subtitle: s['accPushSub'],
                    onTap: () => push(PushSettingsScreen(service: PushService.active!, languageCode: s.lang)),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Text(s['accPushMissing'], key: const Key('push-unavailable'), style: ZV31Text.caption.copyWith(color: z.inkMuted)),
                  ),
                ZV31ListRow(
                  key: const Key('settings-marketing'),
                  leading: AccountGlyph(icon: Icons.campaign_outlined, color: z.ink),
                  title: s['mktRow'],
                  subtitle: s['accMarketingSub'],
                  onTap: () => push(MarketingConsentScreen(api: consentApiOf(context))),
                ),
              ]),
            );
          },
        ),
      ],
    );
  }
}
