import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_realtime/zangar_realtime.dart';

import '../realtime/live.dart';
import '../ui/feed_when.dart';
import '../ui/settings/settings_common.dart';
import '../ui/settings/v31_parts.dart';
import '../ui/strings.dart';
import 'events_api.dart';

/// «Platform events» opened on its own, from the Today board.
class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key, required this.api});

  final EventsApi api;

  @override
  Widget build(BuildContext context) => SubpageScaffold(
    title: Strings.of(context)['evOpen'],
    body: v31Scope((context) => EventsList(api: api)),
  );
}

/// Event center (slot 007, Figma 127:247625): the server's platform events of the last 30 days as one list, in the
/// rows of the alerts beside it. Only real events are shown.
class EventsList extends StatefulWidget {
  const EventsList({super.key, required this.api, this.header});

  final EventsApi api;

  /// The tabs of the alerts page, above the list.
  final Widget? header;

  @override
  State<EventsList> createState() => _EventsListState();
}

class _EventsListState extends State<EventsList> {
  static const _pageSize = 50;
  static const _days = 30;

  int _page = 0;
  late Future<EventPage> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<EventPage> _read() => widget.api.platformEvents(days: _days, limit: _pageSize, offset: _page * _pageSize);

  void _load() {
    _future = _read()..ignore(); // the builder renders the error; an early failure must not be reported as unhandled
  }

  Future<void> _refreshLive() {
    final shown = _future;
    return silently(_read, (page) {
      // A page chosen meanwhile wins.
      if (mounted && identical(shown, _future)) {
        setState(() {
          _future = SynchronousFuture(page);
        });
      }
    });
  }

  void _go(int page) => setState(() {
    _page = page;
    _load();
  });

  static IconData _icon(String severity) => switch (severity) {
    'critical' => Icons.error_outline,
    'warning' => Icons.warning_amber_outlined,
    'confirmation' => Icons.check_circle_outline,
    _ => Icons.notifications_none,
  };

  static String _severity(Strings s, String severity) => switch (severity) {
    'critical' => s['evCritical'],
    'warning' => s['evWarning'],
    'confirmation' => s['evConfirm'],
    _ => s['evInfo'],
  };

  static String _title(Strings s, PlatformEvent e) {
    final known = s['ev.${e.code}'];
    // Strings returns the key itself when a code has no translation.
    return known == 'ev.${e.code}' ? s['ev.other'] : known;
  }

  @override
  Widget build(BuildContext context) => RealtimeRefresh(
    topics: LiveTopics.everything,
    onRefresh: _refreshLive,
    child: RefreshIndicator(
      onRefresh: () {
        setState(_load);
        return _future.then((_) {}, onError: (_) {}); // the list shows the error
      },
      child: FutureBuilder<EventPage>(
        future: _future,
        builder: (context, snapshot) => LayoutBuilder(
          builder: (context, box) {
            final compact = box.maxWidth < 600;
            return ListView(
              key: const Key('ev-list'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(compact ? ZSpace.md : ZSpace.lg),
              children: [
                if (widget.header != null) ...[widget.header!, const SizedBox(height: 16)],
                ..._body(context, snapshot, compact),
              ],
            );
          },
        ),
      ),
    ),
  );

  List<Widget> _body(BuildContext context, AsyncSnapshot<EventPage> snapshot, bool compact) {
    final s = Strings.of(context);
    if (snapshot.connectionState != ConnectionState.done) {
      return const [ZSkeleton(key: Key('ev-loading'), height: 160)];
    }
    final page = snapshot.data;
    if (snapshot.hasError || page == null) {
      return [ZV31State.error(key: const Key('ev-error'), title: s['overviewUnavailable'], action: s['evRetry'], onAction: () => setState(_load))];
    }
    if (page.items.isEmpty) return [ZV31State.empty(key: const Key('ev-empty'), title: s['evEmpty'])];
    final z = ZV31.of(context);
    return [
      V31Pane(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          children: [
            for (final (i, e) in page.items.indexed) ...[if (i > 0) Divider(height: 1, color: z.divider), _row(context, e, compact)],
          ],
        ),
      ),
      if (page.total > _pageSize) _pager(s, page.total),
    ];
  }

  Widget _row(BuildContext context, PlatformEvent e, bool compact) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final when = feedWhen(context, e.at);
    final kind = s['ev.kind.${e.kind}'];
    return V31ListRow(
      key: Key('ev-${e.id}'),
      leading: Semantics(label: _severity(s, e.severity), child: V31IconTile(_icon(e.severity))),
      title: _title(s, e),
      subtitle: compact ? '$kind\n$when' : kind,
      trailing: compact ? null : Text(when, style: ZV31Text.body.copyWith(color: z.ink)),
    );
  }

  /// The frame draws none; it appears only when there is more than one page to reach.
  Widget _pager(Strings s, int total) {
    final pages = (total / _pageSize).ceil();
    return Padding(
      padding: const EdgeInsets.only(top: ZSpace.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton(key: const Key('ev-prev'), onPressed: _page > 0 ? () => _go(_page - 1) : null, child: Text(s['evPrev'])),
          Text('${s['evPage']} ${_page + 1} ${s['evOf']} $pages'),
          TextButton(key: const Key('ev-next'), onPressed: _page + 1 < pages ? () => _go(_page + 1) : null, child: Text(s['evNext'])),
        ],
      ),
    );
  }
}
