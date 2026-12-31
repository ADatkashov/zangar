import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../beauty_kit.dart';
import '../beauty_strings.dart';
import '../booking_screen.dart';

/// The salon's feed: what clients and specialists did with bookings.
class SalonNotificationsScreen extends StatefulWidget {
  const SalonNotificationsScreen({super.key, required this.api});
  final BeautyApi api;

  @override
  State<SalonNotificationsScreen> createState() => _SalonNotificationsScreenState();
}

class _SalonNotificationsScreenState extends State<SalonNotificationsScreen> {
  int _revision = 0;

  static const _icons = {
    'create': Icons.event_available_outlined,
    'cancel': Icons.close,
    'decline': Icons.close,
    'reschedule': Icons.swap_horiz,
    'accept': Icons.check,
    'start': Icons.play_arrow_outlined,
    'complete': Icons.check,
    'price_propose': Icons.payments_outlined,
    'price_accept': Icons.check,
    'price_decline': Icons.close,
  };

  Future<void> _readAll() async {
    await beautyRun(context, widget.api.markNotificationsRead);
    if (mounted) setState(() => _revision++);
  }

  Future<void> _open(BeautyEvent item) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: widget.api, id: item.appointmentId)));
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    return BeautyPage(
      title: s['notifications'],
      body: BeautyLoad<BeautyFeed>(
        key: ValueKey(_revision),
        load: widget.api.notifications,
        builder: (context, feed, _) {
          if (feed.items.isEmpty) {
            return BeautyList(children: [SizedBox(height: 300, child: ZEmptyState(title: s['noNotifications']))]);
          }
          return BeautyList(children: [
            FilledButton.tonal(key: const Key('read-all'), onPressed: _readAll, child: Text(s['readAll'])),
            BizRows(children: [
              for (final item in feed.items)
                BizRow(
                  key: Key('notification-${item.id}'),
                  icon: _icons[item.action] ?? Icons.event_note_outlined,
                  title: '${s[_icons.containsKey(item.action) ? 'n_${item.action}' : 'n_other']} · ${item.number}',
                  subtitle: '${item.title} · ${day(context, item.at)}, ${clock(item.at)}',
                  trailing: item.read
                      ? null
                      : Icon(Icons.circle, size: 8, color: Theme.of(context).colorScheme.primary, semanticLabel: s['newOne']),
                  onTap: () => _open(item),
                ),
            ]),
          ]);
        },
      ),
    );
  }
}
