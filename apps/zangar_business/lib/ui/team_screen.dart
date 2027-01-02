import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';
import 'package:zangar_workspaces/zangar_workspaces.dart';

import 'biz_states.dart';
import '../access/partner_access.dart';
import '../orders/members_api.dart';
import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../services/services_api.dart';
import 'employee_screen.dart';
import 'members_screen.dart';
import 'notifications_screen.dart';
import 'specialist_form.dart';
import 'strings.dart';
import 'team_specialist_card.dart';
import 'team_stats_screen.dart';
import 'team_v31.dart';
import 'v31_work_theme.dart';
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
  List<Specialist>? _list;
  final Map<String, SpecialistStats> _stats = {};
  int _generation = 0;
  int _inFlight = 0;
  Iterator<Specialist>? _pending;
  bool _failed = false;
  _TeamFilter _filter = _TeamFilter.all;
  final _search = TextEditingController();
  int _unread = 0;
  int _unreadRequest = 0;

  @override
  Set<String> get liveTopics => const {RealtimeTopics.availability, RealtimeTopics.membership, RealtimeTopics.order, RealtimeTopics.review, RealtimeTopics.notification};

  /// Ratings are replaced one by one, so the cards never blink.
  @override
  Future<void> liveReload() async {
    unawaited(_loadUnread());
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
    unawaited(_loadUnread());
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

  Future<void> _loadUnread() async {
    final request = ++_unreadRequest;
    try {
      final unread = (await widget.api.notifications()).unread;
      if (mounted && request == _unreadRequest) setState(() => _unread = unread);
    } catch (_) {
      // the bell stays without its dot
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NotificationsScreen(api: widget.api)));
    if (mounted) await _loadUnread();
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
  Widget build(BuildContext context) => V31WorkTheme(child: Builder(builder: _page));

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final l = _list;
    final access = PartnerAccessScope.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        // BZ-V3-070 draws no refresh control: pulling the list reads it again.
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(header: true, child: Text(s['team'], style: ZV31Text.headline.copyWith(color: z.ink))),
                ),
                ZV31IconButton(key: const Key('team-notifications'), glyph: ZV31Glyph.bell, label: s['notificationsTitle'], badge: _unread > 0, onPressed: _openNotifications),
              ],
            ),
            const WorkspaceSegments(padding: EdgeInsets.only(top: 8)),
            const SizedBox(height: 12),
            ..._controls(context, s, l),
            ..._body(s, l),
            // With no one yet the empty state is the whole screen: its button adds the first one.
            if (l != null && l.isNotEmpty) ...[
              ZV31ListRow(
                key: const Key('team-stats-row'),
                leading: const TeamIconTile(Icons.bar_chart_outlined),
                title: s['teamStatsTitle'],
                subtitle: s['teamStatsHint'],
                onTap: () => _push(TeamStatsScreen(api: widget.api)),
              ),
            ],
            if (l != null && widget.api is MembersApi && access.allows('MEMBERS_INVITE_LOW'))
              ZV31ListRow(
                key: const Key('team-members-row'),
                leading: const TeamIconTile(Icons.group_outlined),
                title: s['membersTitle'],
                subtitle: s['membersHint'],
                onTap: () => _push(MembersScreen(members: widget.api as MembersApi, orders: widget.api)),
              ),
            if (l != null && l.isNotEmpty) ...[
              if (access.canWriteSchedule) ...[
                const SizedBox(height: 8),
                FilledButton.icon(
                  key: const Key('add-specialist'),
                  onPressed: () => _edit(),
                  icon: const Icon(Icons.add),
                  label: Text(s['teamAddEmployee'], textAlign: TextAlign.center),
                ),
              ],
            ],
          ],
          ),
        ),
      ),
    );
  }

  List<Widget> _controls(BuildContext context, Strings s, List<Specialist>? l) {
    final z = ZV31.of(context);
    OutlineInputBorder border(Color color) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(z.radiusControl), borderSide: BorderSide(color: color));
    TeamChip chip(_TeamFilter f, String label) =>
        TeamChip(key: Key('team-filter-${f.name}'), label: label, selected: _filter == f, onTap: () => setState(() => _filter = f));
    return [
      TextField(
        key: const Key('team-search'),
        controller: _search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: s['teamSearch'],
          hintMaxLines: 2,
          prefixIcon: Icon(Icons.search, color: z.inkMuted),
          fillColor: z.surfaceAlt,
          border: border(z.surfaceAlt),
          enabledBorder: border(z.surfaceAlt),
          focusedBorder: border(z.primary),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          chip(_TeamFilter.all, l == null ? s['teamAll'] : '${s['teamAll']} ${l.length}'),
          chip(_TeamFilter.active, s['teamActive']),
          chip(_TeamFilter.inactive, s['teamInactive']),
        ],
      ),
      const SizedBox(height: 8),
    ];
  }

  List<Widget> _body(Strings s, List<Specialist>? l) {
    if (_failed && l == null) {
      return [
        BizErrorState(
          key: const Key('team-error'),
          title: s['loadFailedTitle'],
          message: s['loadFailedBody'],
          retryLabel: s['retry'],
          onRetry: _load,
        ),
      ];
    }
    if (l == null) return const [BizLoading(padding: EdgeInsets.zero)];
    if (l.isEmpty) {
      return [
        BizEmptyState(
          key: const Key('team-empty'),
          title: s['teamEmptyTitle'],
          message: s[PartnerAccessScope.of(context).canWriteSchedule ? 'teamEmptyAdd' : 'teamEmptyBody'],
          actionLabel: PartnerAccessScope.of(context).canWriteSchedule ? s['teamAddEmployee'] : null,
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
      for (final p in v) ...[
        TeamSpecialistCard(person: p, stats: _stats[p.id], onTap: () => _openProfile(p)),
        const Divider(height: 1),
      ],
    ];
  }
}
