import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart' show formatDayLong;
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'visit_card.dart';
import 'workspaces.dart';

/// The server-derived feed of the specialist's visits. There is no «new review» event.
class BeautyNotificationsScreen extends StatelessWidget {
  const BeautyNotificationsScreen({super.key, required this.beauty});
  final BeautyWorkspace beauty;

  @override
  Widget build(BuildContext context) => BeautyPage(
    title: BeautyStrings.of(context)['notifications'],
    body: BeautyLoad<ProFeed>(
      load: beauty.api.notifications,
      changes: beauty.changes,
      builder: (context, feed, reload) {
        final s = BeautyStrings.of(context);
        return BeautyList(
          children: [
            if (feed.unread > 0) ...[
              BeautyButton(
                key: const Key('read-all'),
                label: s['readAll'],
                soft: true,
                onPressed: () async {
                  if (await beautyRun(context, beauty.api.markNotificationsRead)) await reload();
                },
              ),
              const SizedBox(height: 8),
            ],
            if (feed.items.isEmpty) BeautyEmpty(s['notificationsEmpty']),
            for (final n in feed.items) _row(context, s, n),
          ],
        );
      },
    ),
  );

  Widget _row(BuildContext context, BeautyStrings s, ProNotice n) {
    final key = switch (n.action) {
      'assign' || 'confirm' => 'ntf_assign',
      'reschedule' || 'cancel' || 'start' || 'complete' || 'no_show' || 'decline' => 'ntf_${n.action}',
      _ => 'ntf_generic',
    };
    final z = ZangarColors.of(context);
    return BeautyItem(
      key: Key('notice-${n.id}'),
      icon: Icons.notifications_none,
      title: '${s[key]} · #${n.number}',
      subtitle: '${n.serviceTitle} · ${ago(s, n.at)}',
      trailing: n.read
          ? null
          : Semantics(
              label: s['unreadDot'],
              child: Icon(Icons.circle, size: 9, color: z.primary),
            ),
      onTap: () => openVisit(context, beauty, n.appointmentId),
    );
  }
}

/// «2 мин назад», «вчера, 11:05», «21 декабря».
String ago(BeautyStrings s, DateTime at) {
  final now = CityTime.now();
  final minutes = now.difference(at).inMinutes;
  if (minutes < 1) return s['now'];
  if (minutes < 60) return s['minAgo'].replaceAll('{n}', '$minutes');
  final days = dateOf(now).difference(dateOf(at)).inDays;
  if (days == 0) return clock(at);
  if (days == 1) return '${s['yesterday']}, ${clock(at)}';
  return formatDayLong(s.lang, at);
}
