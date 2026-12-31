import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../access/partner_access.dart';
import '../orders/members_api.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
import 'biz_chrome.dart';
import 'employee_screen.dart';
import 'members_screen.dart';
import 'schedule_screen.dart';
import 'specialist_form.dart';
import 'strings.dart';
import 'team_specialist_card.dart';
import 'team_stats_screen.dart';
import '../realtime/live_reload.dart';

export 'specialist_form.dart';

/// The company's specialists. The partner adds a specialist, renames, switches the shift and ends the employment; the server enforces the
/// rules (e.g. no deactivation with live jobs). Linking a login account stays with ZANGAR.
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key, required this.api, this.services});
  final OrdersApi api;
  final ServicesApi? services;

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

enum _TeamFilter { all, active, inactive }

class _TeamScreenState extends State<TeamScreen> with LiveReload<TeamScreen> {
  static const _toolbarFont = 14.0;

  double _captionWidth(BuildContext context, String text, TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: (style ?? DefaultTextStyle.of(context).style).copyWith(fontSize: _toolbarFont)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  List<Specialist>? _list;
  final Map<String, SpecialistStats> _stats = {};
  int _generation = 0;
  int _inFlight = 0;
  Iterator<Specialist>? _pending;
  bool _failed = false;
  _TeamFilter _filter = _TeamFilter.all;
  final _search = TextEditingController();

  @override
  Set<String> get liveTopics => const {RealtimeTopics.availability, RealtimeTopics.membership, RealtimeTopics.order, RealtimeTopics.review};

  /// Ratings are replaced one by one, so the cards never blink.
  @override
  Future<void> liveReload() async {
    final generation = ++_generation;
    _pending = null;
    final team = await widget.api.specialists();
    if (!mounted || generation != _generation) return;
    setState(() {
      _list = team;
      _failed = false;
    });
    _pending = team.iterator;
    _drainStats();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    _pending = null;
    setState(() {
      _failed = false;
      _stats.clear();
    });
    try {
      final team = await widget.api.specialists();
      if (!mounted || generation != _generation) return;
      setState(() => _list = team);
      _pending = team.iterator;
      _drainStats();
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _list = null;
        _failed = true;
      });
    }
  }

  // Share the request budget across refreshes, including outstanding calls.
  void _drainStats() {
    final pending = _pending;
    if (!mounted || pending == null) return;
    while (_inFlight < 4 && pending.moveNext()) {
      _inFlight++;
      _loadStats(pending.current.id, _generation);
    }
  }

  Future<void> _loadStats(String id, int generation) async {
    try {
      final st = await widget.api.specialistStats(id);
      if (!mounted || generation != _generation) return;
      setState(() => _stats[id] = st);
    } catch (_) {
      // Ratings are optional. Never substitute a previous refresh's value.
    } finally {
      _inFlight--;
      _drainStats();
    }
  }

  Future<void> _edit([Specialist? existing]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => SpecialistFormScreen(api: widget.api, services: widget.services, existing: existing),
      ),
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _invite() async {
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute<bool>(builder: (_) => SpecialistFormScreen(api: widget.api, services: widget.services, invite: true)));
    if (saved == true && mounted) _load();
  }

  /// The card opens the employee profile; editing one field stays a sheet from there.
  Future<void> _openProfile(Specialist person) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EmployeeScreen(api: widget.api, services: widget.services, specialist: person),
      ),
    );
    if (mounted) await _load();
  }

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  List<Specialist> _visible(List<Specialist> all, String lang) {
    final q = _search.text.trim().toLowerCase();
    return [
      for (final p in all)
        if ((_filter == _TeamFilter.all || (_filter == _TeamFilter.active) == p.active) &&
            (q.isEmpty || p.name.toLowerCase().contains(q) || (p.specialtyFor(lang) ?? '').toLowerCase().contains(q)))
          p,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final l = _list;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          BizHeader(
            title: s['v2Specialists'],
            trailing: [
              PopupMenuButton<String>(
                key: const Key('team-menu'),
                tooltip: s['teamMenu'],
                icon: const Icon(Icons.more_horiz),
                onSelected: (v) {
                  switch (v) {
                    case 'stats':
                      _push(TeamStatsScreen(api: widget.api));
                    case 'schedule':
                      _push(ScheduleScreen(api: widget.api));
                    case 'invite':
                      _invite();
                    case 'members':
                      _push(MembersScreen(members: widget.api as MembersApi, orders: widget.api));
                    case 'refresh':
                      _load();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'stats', key: const Key('open-team-stats'), child: Text(s['teamStatsTitle'])),
                  PopupMenuItem(value: 'schedule', key: const Key('open-schedule'), child: Text(s['scheduleTitle'])),
                  if (PartnerAccessScope.of(context).canWriteSchedule)
                    PopupMenuItem(value: 'invite', key: const Key('team-invite'), child: Text(s['inviteSpecialist'])),
                  if (widget.api is MembersApi && PartnerAccessScope.of(context).allows('MEMBERS_INVITE_LOW'))
                    PopupMenuItem(value: 'members', key: const Key('open-members'), child: Text(s['membersTitle'])),
                  PopupMenuItem(value: 'refresh', key: const Key('refresh-team'), child: Text(s['refresh'])),
                ],
              ),
            ],
          ),
          _controls(s, l),
          ..._body(s, l),
          const SizedBox(height: ZSpace.lg),
        ],
      ),
    );
  }

  Widget _controls(Strings s, List<Specialist>? l) {
    final z = ZangarColors.of(context);
    int count(bool? active) => l == null ? 0 : l.where((p) => active == null || p.active == active).length;
    Widget pill(_TeamFilter f, String label, int n) {
      final on = _filter == f;
      return Expanded(
        child: Material(
          color: on ? z.primary : z.primaryContainer,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: Key('team-filter-${f.name}'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _filter = f),
            child: Container(
              height: 48,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$label ($n)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: on ? Theme.of(context).colorScheme.onPrimary : z.ink),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.sm),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final field = TextField(
                key: const Key('team-search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: s['teamSearch'],
                  hintStyle: const TextStyle(fontSize: _toolbarFont),
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: z.primaryContainer,
                  contentPadding: EdgeInsets.zero,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: z.primary),
                  ),
                ),
              );
              final add = FilledButton.icon(
                key: const Key('add-specialist'),
                onPressed: () => _edit(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: const Icon(Icons.add),
                label: Text(s['teamAddEmployee'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: _toolbarFont)),
              );
              // Side by side as on ref 47 only while both captions fit; otherwise the search sits above the button.
              final row = (c.maxWidth - ZSpace.sm) / 11;
              final fits = _captionWidth(context, s['teamSearch'], Theme.of(context).textTheme.bodyLarge) + 56 <= row * 5 &&
                  _captionWidth(context, s['teamAddEmployee'], Theme.of(context).textTheme.labelLarge) + 56 <= row * 6;
              if (!PartnerAccessScope.of(context).canWriteSchedule) return SizedBox(height: 52, width: double.infinity, child: field);
              if (!fits || MediaQuery.textScalerOf(context).scale(14) > 18) {
                return Column(
                  children: [
                    SizedBox(height: 52, child: field),
                    const SizedBox(height: ZSpace.sm),
                    SizedBox(width: double.infinity, child: add),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 5, child: SizedBox(height: 52, child: field)),
                  const SizedBox(width: ZSpace.sm),
                  Expanded(flex: 6, child: add),
                ],
              );
            },
          ),
          const SizedBox(height: ZSpace.sm),
          Row(
            children: [
              pill(_TeamFilter.all, s['teamAll'], count(null)),
              const SizedBox(width: ZSpace.sm),
              pill(_TeamFilter.active, s['teamActive'], count(true)),
              const SizedBox(width: ZSpace.sm),
              pill(_TeamFilter.inactive, s['teamInactive'], count(false)),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _body(Strings s, List<Specialist>? l) {
    if (_failed && l == null) {
      return [
        ZErrorState(
          key: const Key('team-error'),
          title: s['loadFailedTitle'],
          message: s['loadFailedBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        ),
      ];
    }
    if (l == null) {
      return [
        const Padding(
          padding: EdgeInsets.all(ZSpace.xl),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (l.isEmpty) {
      return [
        ZEmptyState(
          key: const Key('team-empty'),
          title: s['teamEmptyTitle'],
          message: s['teamEmptyBody'],
          actionLabel: PartnerAccessScope.of(context).canWriteSchedule ? s['addSpecialist'] : null,
          onAction: PartnerAccessScope.of(context).canWriteSchedule ? _edit : null,
        ),
      ];
    }
    final v = _visible(l, s.lang);
    if (v.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(ZSpace.xl),
          child: Center(child: Text(s['teamNoMatch'], key: const Key('team-no-match'))),
        ),
      ];
    }
    return [
      for (final p in v)
        Padding(padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xs), child: TeamSpecialistCard(person: p, stats: _stats[p.id], onTap: () => _openProfile(p))),
    ];
  }
}
