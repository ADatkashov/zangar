import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart' show formatDay;
import 'kit.dart';
import 'strings.dart';
import 'v31.dart';
import 'visit_card.dart';
import 'workspaces.dart';

typedef _Feed = ({ProFeed feed, Map<String, DateTime> starts});

/// The server-derived feed of the specialist's visits (Figma V3.1 `127:204322`). There is no «new review» event.
class BeautyNotificationsScreen extends StatefulWidget {
  const BeautyNotificationsScreen({super.key, required this.beauty});
  final BeautyWorkspace beauty;

  @override
  State<BeautyNotificationsScreen> createState() => _BeautyNotificationsScreenState();
}

class _BeautyNotificationsScreenState extends State<BeautyNotificationsScreen> {
  /// The bottom zone lives outside the loaded list, so it is told what the list shows.
  final _unread = ValueNotifier<int>(0);
  Future<void> Function()? _reload;

  @override
  void dispose() {
    _unread.dispose();
    super.dispose();
  }

  /// The feed carries no visit time, so a new visit's time is read from the visits; without them the row has its age only.
  Future<_Feed> _load() async {
    final api = widget.beauty.api;
    final visits = api.appointments().then<List<Appointment>>((v) => v, onError: (Object _) => <Appointment>[]);
    final feed = await api.notifications();
    final starts = {for (final v in await visits) v.id: v.start};
    if (mounted) _unread.value = feed.unread;
    return (feed: feed, starts: starts);
  }

  Future<void> _markRead() async {
    if (await beautyRun(context, widget.beauty.api.markNotificationsRead)) await _reload?.call();
  }

  @override
  Widget build(BuildContext context) => BeautyV31Page(
    title: BeautyStrings.of(context)['notifications'],
    bottom: ValueListenableBuilder<int>(
      valueListenable: _unread,
      builder: (context, unread, _) => unread == 0
          ? const SizedBox.shrink()
          : ZV31Button(
              key: const Key('read-all'),
              label: BeautyStrings.of(context)['readAll'],
              style: ZV31ButtonStyle.secondary,
              onPressed: _markRead,
            ),
    ),
    body: BeautyLoad<_Feed>(
      load: _load,
      changes: widget.beauty.changes,
      builder: (context, data, reload) {
        _reload = reload;
        final s = BeautyStrings.of(context);
        return BeautyList(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          children: [
            if (data.feed.items.isEmpty) BeautyEmptyLine(s['notificationsEmpty']),
            for (final (i, n) in data.feed.items.indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              _row(context, s, n, data.starts[n.appointmentId]),
            ],
          ],
        );
      },
    ),
  );

  Widget _row(BuildContext context, BeautyStrings s, ProNotice n, DateTime? start) {
    final (key, glyph) = switch (n.action) {
      'assign' || 'confirm' => ('ntf_assign', ZV31Glyph.bell),
      'reschedule' => ('ntf_reschedule', ZV31Glyph.calendar),
      'cancel' || 'decline' || 'no_show' => ('ntf_${n.action}', ZV31Glyph.removeCircle),
      'start' || 'complete' => ('ntf_${n.action}', ZV31Glyph.checkCircle),
      _ => ('ntf_generic', ZV31Glyph.info),
    };
    return ZV31ListRow(
      key: Key('notice-${n.id}'),
      icon: glyph,
      title: s[key],
      subtitle: [if (key == 'ntf_assign' && start != null) _when(s, start), ago(s, n.at)].join(' · '),
      onTap: () => openVisit(context, widget.beauty, n.appointmentId),
    );
  }

  /// «Сегодня 13:30», «29 дек 13:30».
  String _when(BeautyStrings s, DateTime at) {
    final days = dateOf(at).difference(dateOf(CityTime.now())).inDays;
    return '${days == 0 ? s['ntfToday'] : formatDay(s.lang, at)} ${clock(at)}';
  }
}

/// «только что», «5 мин назад», «1 ч назад», «вчера», «21 дек».
String ago(BeautyStrings s, DateTime at) {
  final now = CityTime.now();
  final minutes = now.difference(at).inMinutes;
  if (minutes < 1) return s['now'];
  if (minutes < 60) return s['minAgo'].replaceAll('{n}', '$minutes');
  final days = dateOf(now).difference(dateOf(at)).inDays;
  if (days == 0) return s['hoursAgo'].replaceAll('{n}', '${minutes ~/ 60}');
  if (days == 1) return s['yesterday'];
  return formatDay(s.lang, at);
}
