import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:zangar_realtime/zangar_realtime.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'events_api.dart';
import '../ui/control_palette.dart';
import '../ui/settings/settings_common.dart';
import '../realtime/live.dart';

/// Event center (slot 007): server-derived platform events with severity counts, tabs, period and paging.
/// Only real events are shown; system events the platform does not collect are stated, not invented.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key, required this.api});

  final EventsApi api;

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  static const _pageSize = 50;
  static const _periods = [1, 7, 30];
  static const _tabs = ['', 'critical', 'warning', 'confirmation', 'info'];

  int _days = 7;
  String _severity = '';
  int _page = 0;
  late Future<EventPage> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<EventPage> _read() => widget.api.platformEvents(
    days: _days,
    severity: _severity,
    limit: _pageSize,
    offset: _page * _pageSize,
  );

  void _load() {
    _future = _read()..ignore(); // the builder renders the error; an early failure must not be reported as unhandled
  }

  Future<void> _refreshLive() {
    final shown = _future;
    return silently(_read, (page) {
      // A tab, period or page chosen meanwhile wins.
      if (mounted && identical(shown, _future)) setState(() { _future = SynchronousFuture(page); });
    });
  }

  void _change(VoidCallback update) => setState(() {
    update();
    _load();
  });

  static (IconData, Color) _look(String severity) => switch (severity) {
    'critical' => (Icons.error_outline, const Color(0xFFD92D20)),
    'warning' => (Icons.warning_amber_rounded, const Color(0xFFF79009)),
    'confirmation' => (Icons.check_circle_outline, const Color(0xFF12B76A)),
    _ => (Icons.info_outline, controlViolet),
  };

  String _label(Strings s, String severity) => switch (severity) {
    'critical' => s['evCritical'],
    'warning' => s['evWarning'],
    'confirmation' => s['evConfirm'],
    'info' => s['evInfo'],
    _ => s['evAll'],
  };

  String _title(Strings s, PlatformEvent e) {
    final known = s['ev.${e.code}'];
    // Strings returns the key itself when a code has no translation.
    return known == 'ev.${e.code}' ? s['ev.other'] : known;
  }

  String _when(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.day)}.${two(t.month)}.${t.year} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) =>
      RealtimeRefresh(topics: LiveTopics.everything, onRefresh: _refreshLive, child: _screen(context));

  Widget _screen(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    return SubpageScaffold(
      title: s['evTitle'],
      body: FutureBuilder<EventPage>(
        future: _future,
        builder: (context, snapshot) {
          final page = snapshot.data;
          final loading = snapshot.connectionState != ConnectionState.done;
          final counts = page?.counts;
          int? countOf(String sev) => counts == null
              ? null
              : switch (sev) {
                  'critical' => counts.critical,
                  'warning' => counts.warning,
                  'confirmation' => counts.confirmation,
                  'info' => counts.info,
                  _ =>
                    counts.critical +
                        counts.warning +
                        counts.confirmation +
                        counts.info,
                };
          final pages = page == null
              ? 1
              : (page.total / _pageSize).ceil().clamp(1, 1 << 30);
          return ListView(
            padding: const EdgeInsets.all(ZSpace.md),
            children: [
              Text(s['evSubtitle'], style: t.bodyMedium),
              const SizedBox(height: ZSpace.md),
              LayoutBuilder(
                builder: (context, box) {
                  // Phones: two tiles per row; wider screens keep fixed 200 dp tiles in one row.
                  final tile = box.maxWidth < 700
                      ? (box.maxWidth - ZSpace.md) / 2
                      : 200.0;
                  return Wrap(
                    spacing: ZSpace.md,
                    runSpacing: ZSpace.md,
                    children: [
                      for (final sev in _tabs)
                        SizedBox(
                          width: tile,
                          child: ZCard(
                            key: Key('ev-count-${sev.isEmpty ? 'all' : sev}'),
                            child: Row(
                              children: [
                                Icon(
                                  sev.isEmpty
                                      ? Icons.notifications_none
                                      : _look(sev).$1,
                                  color: sev.isEmpty
                                      ? controlViolet
                                      : _look(sev).$2,
                                ),
                                const SizedBox(width: ZSpace.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      // A long name shrinks instead of breaking mid-word.
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: AlignmentDirectional.centerStart,
                                        child: Text(_label(s, sev), style: t.bodySmall),
                                      ),
                                      countOf(sev) == null
                                          ? const ZSkeleton(
                                              width: 40,
                                              height: 22,
                                            )
                                          : Text(
                                              '${countOf(sev)}',
                                              style: t.headlineSmall,
                                            ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: ZSpace.md),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: ZSpace.xs,
                  children: [
                    for (final sev in _tabs)
                      ChoiceChip(
                        key: Key('ev-tab-${sev.isEmpty ? 'all' : sev}'),
                        showCheckmark: false,
                        label: Text(sev.isEmpty ? s['evFeed'] : _label(s, sev)),
                        selected: _severity == sev,
                        onSelected: (_) => _change(() {
                          _severity = sev;
                          _page = 0;
                        }),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: ZSpace.sm),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: ZSpace.xs,
                children: [
                  Text('${s['evPeriod']}:', style: t.bodyMedium),
                  for (final d in _periods) ...[
                    ChoiceChip(
                      key: Key('ev-days-$d'),
                      showCheckmark: false,
                      label: Text(s['evDays$d']),
                      selected: _days == d,
                      onSelected: (_) => _change(() {
                        _days = d;
                        _page = 0;
                      }),
                    ),
                  ],
                  IconButton(
                    key: const Key('ev-refresh'),
                    tooltip: s['refresh'],
                    onPressed: () => setState(_load),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: ZSpace.sm),
              if (loading)
                const Padding(
                  padding: EdgeInsets.all(ZSpace.lg),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (snapshot.hasError)
                ZCard(
                  key: const Key('ev-error'),
                  child: Column(
                    children: [
                      Text(s['overviewUnavailable'], style: t.bodyMedium),
                      const SizedBox(height: ZSpace.sm),
                      OutlinedButton(
                        key: const Key('ev-retry'),
                        onPressed: () => setState(_load),
                        child: Text(s['evRetry']),
                      ),
                    ],
                  ),
                )
              else if (page!.items.isEmpty)
                ZCard(
                  key: const Key('ev-empty'),
                  child: Center(child: Text(s['evEmpty'], style: t.bodyMedium)),
                )
              else
                ZCard(
                  child: Column(
                    children: [
                      for (final e in page.items)
                        ListTile(
                          key: Key('ev-${e.id}'),
                          contentPadding: EdgeInsets.zero, // the card pads already
                          leading: Icon(
                            _look(e.severity).$1,
                            color: _look(e.severity).$2,
                          ),
                          title: Text(_title(s, e)),
                          subtitle: Text(
                            '${s['ev.kind.${e.kind}']} · ${_when(e.at)}',
                          ),
                          trailing: Text(
                            _label(s, e.severity),
                            style: t.labelSmall?.copyWith(
                              color: _look(e.severity).$2,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              if (page != null && page.total > _pageSize)
                Padding(
                  padding: const EdgeInsets.only(top: ZSpace.sm),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        key: const Key('ev-prev'),
                        onPressed: _page > 0
                            ? () => _change(() => _page--)
                            : null,
                        child: Text(s['evPrev']),
                      ),
                      Text('${s['evPage']} ${_page + 1} ${s['evOf']} $pages'),
                      TextButton(
                        key: const Key('ev-next'),
                        onPressed: _page + 1 < pages
                            ? () => _change(() => _page++)
                            : null,
                        child: Text(s['evNext']),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: ZSpace.md),
              Text(s['evNote'], style: t.bodySmall),
            ],
          );
        },
      ),
    );
  }
}
