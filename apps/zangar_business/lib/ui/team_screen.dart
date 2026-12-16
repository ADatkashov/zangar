import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'employee_screen.dart';
import 'schedule_screen.dart';
import 'specialist_schedule_screen.dart';
import 'strings.dart';
import 'team_stats_screen.dart';

/// The company's specialists. The partner adds a specialist, renames, switches the shift and ends the employment; the server enforces the
/// rules (e.g. no deactivation with live jobs). Linking a login account stays with ZANGAR.
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key, required this.api});
  final OrdersApi api;

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

enum _TeamFilter { all, active, inactive }

class _TeamScreenState extends State<TeamScreen> {
  List<Specialist>? _list;
  final Map<String, SpecialistStats> _stats = {};
  int _generation = 0;
  int _inFlight = 0;
  Iterator<Specialist>? _pending;
  bool _failed = false;
  _TeamFilter _filter = _TeamFilter.all;
  final _search = TextEditingController();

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
      MaterialPageRoute<bool>(builder: (_) => SpecialistFormScreen(api: widget.api, existing: existing)),
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _invite() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => SpecialistFormScreen(api: widget.api, invite: true)),
    );
    if (saved == true && mounted) _load();
  }

  /// The card opens the employee profile; editing one field stays a sheet from there.
  Future<void> _openProfile(Specialist person) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EmployeeScreen(api: widget.api, specialist: person)));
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
            title: s['team'],
            trailing: [
              PopupMenuButton<String>(
                key: const Key('team-menu'),
                tooltip: s['teamMenu'],
                icon: const Icon(Icons.more_horiz, color: Colors.white),
                onSelected: (v) {
                  switch (v) {
                    case 'stats':
                      _push(TeamStatsScreen(api: widget.api));
                    case 'schedule':
                      _push(ScheduleScreen(api: widget.api));
                    case 'invite':
                      _invite();
                    case 'refresh':
                      _load();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'stats', key: const Key('open-team-stats'), child: Text(s['teamStatsTitle'])),
                  PopupMenuItem(value: 'schedule', key: const Key('open-schedule'), child: Text(s['scheduleTitle'])),
                  PopupMenuItem(value: 'invite', key: const Key('team-invite'), child: Text(s['inviteSpecialist'])),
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
          color: on ? z.primary : const Color(0xFFF1EEFB),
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
                  child: Text('$label ($n)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: on ? Colors.white : z.ink)),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.sm),
      child: Column(children: [
        LayoutBuilder(builder: (context, c) {
          final field = TextField(
            key: const Key('team-search'),
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: s['teamSearch'],
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: const Color(0xFFF1EEFB),
              contentPadding: EdgeInsets.zero,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: z.primary)),
            ),
          );
          final add = FilledButton.icon(
            key: const Key('add-specialist'),
            onPressed: () => _edit(),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            icon: const Icon(Icons.add),
            label: Text(s['teamAddEmployee'], maxLines: 1, overflow: TextOverflow.ellipsis),
          );
          // Narrow screens or large text: stack the search field above the add button.
          if (c.maxWidth < 380 || MediaQuery.textScalerOf(context).scale(14) > 18) {
            return Column(children: [SizedBox(height: 52, child: field), const SizedBox(height: ZSpace.sm), SizedBox(width: double.infinity, child: add)]);
          }
          return Row(children: [Expanded(flex: 5, child: SizedBox(height: 52, child: field)), const SizedBox(width: ZSpace.sm), Expanded(flex: 6, child: add)]);
        }),
        const SizedBox(height: ZSpace.sm),
        Row(children: [
          pill(_TeamFilter.all, s['teamAll'], count(null)),
          const SizedBox(width: ZSpace.sm),
          pill(_TeamFilter.active, s['teamActive'], count(true)),
          const SizedBox(width: ZSpace.sm),
          pill(_TeamFilter.inactive, s['teamInactive'], count(false)),
        ]),
      ]),
    );
  }

  List<Widget> _body(Strings s, List<Specialist>? l) {
    if (_failed && l == null) {
      return [ZErrorState(key: const Key('team-error'), title: s['loadFailedTitle'], message: s['loadFailedBody'], retryLabel: s['retry'], onRetry: _load)];
    }
    if (l == null) return [const Padding(padding: EdgeInsets.all(ZSpace.xl), child: Center(child: CircularProgressIndicator()))];
    if (l.isEmpty) {
      return [ZEmptyState(key: const Key('team-empty'), title: s['teamEmptyTitle'], message: s['teamEmptyBody'], actionLabel: s['addSpecialist'], onAction: _edit)];
    }
    final v = _visible(l, s.lang);
    if (v.isEmpty) {
      return [Padding(padding: const EdgeInsets.all(ZSpace.xl), child: Center(child: Text(s['teamNoMatch'], key: const Key('team-no-match'))))];
    }
    return [
      for (final p in v)
        Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.xs, ZSpace.md, ZSpace.xs),
          child: _card(s, p),
        ),
    ];
  }

  Widget _card(Strings s, Specialist p) {
    final z = ZangarColors.of(context);
    final theme = Theme.of(context);
    final stats = _stats[p.id];
    final specialty = p.specialtyFor(s.lang);
    final (stKind, stLabel) = !p.active
        ? (ZStatusKind.neutral, s['teamStInactive'])
        : p.available
        ? (ZStatusKind.confirmed, s['teamStActive'])
        : (ZStatusKind.pending, s['offShift']);
    final initials = p.name.trim().isEmpty ? '?' : p.name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.substring(0, 1).toUpperCase()).join();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('specialist-${p.id}'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openProfile(p),
        child: Ink(
          decoration: BoxDecoration(
            color: z.card,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [BoxShadow(color: Color(0x142A0C8C), blurRadius: 16, offset: Offset(0, 4))],
          ),
          padding: const EdgeInsets.all(ZSpace.md),
          child: Row(children: [
            Container(
              width: 68,
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFFEAE3FC), borderRadius: BorderRadius.circular(14)),
              child: Text(initials, style: TextStyle(color: z.primary, fontSize: 22, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: ZSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                if (specialty != null && specialty.isNotEmpty) Text(specialty, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
                if (stats?.ratingAvg != null)
                  Row(children: [
                    const Icon(Icons.star_rounded, size: 18, color: Color(0xFFFFB400)),
                    const SizedBox(width: 4),
                    Flexible(child: Text('${stats!.ratingAvg!.toStringAsFixed(1)} (${stats.publishedReviews})', key: Key('specialist-rating-${p.id}'), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ]),
              ]),
            ),
            const SizedBox(width: ZSpace.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 128),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: ZStatusBadge(kind: stKind, label: stLabel))),
                const SizedBox(height: 6),
                Row(children: [
                  Icon(p.linked ? Icons.smartphone : Icons.phonelink_erase, size: 18, color: p.linked ? z.ink : z.muted),
                  const SizedBox(width: 4),
                  Flexible(child: Text(p.linked ? s['teamInPro'] : s['teamNotConnected'], key: Key('specialist-link-${p.id}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: p.linked ? z.ink : z.muted))),
                ]),
                if (p.inviteStatus == 'pending')
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(s['invitePending'], key: Key('specialist-invite-${p.id}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFFB45309))))
                else if (p.inviteStatus == 'expired')
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(s['inviteExpired'], key: Key('specialist-invite-${p.id}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: z.danger))),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: z.primary),
          ]),
        ),
      ),
    );
  }
}

/// Add (existing == null), invite by phone (invite == true, B13) or edit one specialist.
class SpecialistForm extends StatefulWidget {
  const SpecialistForm({super.key, required this.api, this.existing, this.invite = false});
  final OrdersApi api;
  final Specialist? existing;
  final bool invite;

  @override
  State<SpecialistForm> createState() => _SpecialistFormState();
}

class _SpecialistFormState extends State<SpecialistForm> {
  late final TextEditingController _name = TextEditingController(text: widget.existing?.name ?? '');
  late final TextEditingController _phone = TextEditingController(text: widget.existing?.phone ?? '');
  late final TextEditingController _specialty = TextEditingController();
  late final TextEditingController _experience = TextEditingController(text: widget.existing?.experienceYears?.toString() ?? '');
  late bool _active = widget.existing?.active ?? true;
  late bool _available = widget.existing?.available ?? true;
  bool _busy = false;
  bool _prefilled = false;
  String? _error;
  late bool _inviteMode = widget.invite;
  List<WorkDay>? _schedule;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) _loadSchedule();
  }

  Future<void> _loadSchedule() async {
    try {
      final days = await widget.api.specialistSchedule(widget.existing!.id);
      if (mounted) setState(() => _schedule = days.isEmpty ? null : days);
    } catch (_) {
      // summary stays hidden; the editor itself reports load failures
    }
  }

  /// Uniform-range summary («Пн – Сб, 09:00 – 19:00») or null without personal hours.
  String? _scheduleSummary(Strings s) {
    final days = _schedule;
    if (days == null || days.isEmpty) return null;
    final sorted = <WorkDay>[...days]..sort((a, b) => a.weekday.compareTo(b.weekday));
    if (!sorted.every((d) => d.start == sorted.first.start && d.end == sorted.first.end)) return null;
    final labels = [s['mon'], s['tue'], s['wed'], s['thu'], s['fri'], s['sat'], s['sun']];
    final contiguous = sorted.every((d) => d.weekday == sorted.first.weekday + sorted.indexOf(d));
    final range = contiguous
        ? (sorted.length == 1 ? labels[sorted.first.weekday - 1] : '${labels[sorted.first.weekday - 1]} – ${labels[sorted.last.weekday - 1]}')
        : [for (final d in sorted) labels[d.weekday - 1]].join(', ');
    return '$range, ${sorted.first.start} – ${sorted.first.end}';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_prefilled) {
      _prefilled = true;
      _specialty.text = widget.existing?.specialtyFor(Strings.of(context).lang) ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _specialty.dispose();
    _experience.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = Strings.of(context);
    if (_name.text.trim().isEmpty) {
      setState(() => _error = s['nameRequired']);
      return;
    }
    if (_inviteMode && _phone.text.trim().isEmpty) {
      setState(() => _error = s['phoneRequired']);
      return;
    }
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final e = widget.existing;
      final lang = s.lang;
      final specialty = _specialty.text.trim().isEmpty ? null : _specialty.text.trim();
      final experience = int.tryParse(_experience.text.trim());
      final phone = _phone.text.trim().isEmpty ? null : _phone.text.trim();
      if (e == null && _inviteMode) {
        await widget.api.inviteSpecialist(
          _name.text,
          phone: phone!,
          specialtyRu: lang == 'ru' ? specialty : null,
          specialtyKk: lang == 'kk' ? specialty : null,
          specialtyEn: lang == 'en' ? specialty : null,
          experienceYears: experience,
        );
      } else if (e == null) {
        await widget.api.addSpecialist(
          _name.text,
          phone: phone,
          specialtyRu: lang == 'ru' ? specialty : null,
          specialtyKk: lang == 'kk' ? specialty : null,
          specialtyEn: lang == 'en' ? specialty : null,
          experienceYears: experience,
        );
      } else {
        await widget.api.updateSpecialist(
          e.id,
          name: _name.text,
          active: _active,
          available: _available,
          phone: phone,
          specialtyRu: lang == 'ru' ? specialty : null,
          specialtyKk: lang == 'kk' ? specialty : null,
          specialtyEn: lang == 'en' ? specialty : null,
          experienceYears: experience,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on OrdersApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.hasLiveJobs
              ? s['hasLiveJobs']
              : e.code == 'specialist_already_exists'
                  ? s['specialistPhoneTaken']
                  : s['actionFailed'];
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = s['actionFailed'];
        });
      }
    }
  }

  Widget _fieldLabel(Strings s, String text, {bool required = false}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.xs),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: text),
          if (required) const TextSpan(text: ' *', style: TextStyle(color: Color(0xFFE5484D))),
        ]),
        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }

  String get _initials {
    final parts = (widget.existing?.name ?? _name.text).trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
  }

  Future<void> _openSchedule() async {
    final existing = widget.existing;
    if (existing == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SpecialistScheduleScreen(api: widget.api, specialist: existing)),
    );
    await _loadSchedule();
  }

  /// Refs 48/50 card layout: identity header (edit), «Основная информация»,
  /// specialty, Pro-connection toggle (add/invite) or schedule + link status
  /// (edit), status switches (edit). Role/employment-type tiles from the mocks
  /// have no backend semantics and are not reproduced.
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZangarColors.of(context);
    final theme = Theme.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final editing = widget.existing != null;
    final existing = widget.existing;
    final activeOn = (existing?.active ?? true) && (existing?.available ?? true);
    Widget medallion(IconData icon) => Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
          child: Icon(icon, color: const Color(0xFF7025EF), size: 22),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, MediaQuery.viewInsetsOf(context).bottom + ZSpace.md),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (editing) ...[
            ZCard(
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFEAE3FC), borderRadius: BorderRadius.circular(999)),
                    child: Text(_initials, style: theme.textTheme.headlineSmall?.copyWith(color: const Color(0xFF7025EF), fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(existing!.name, key: const Key('specialist-form-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        if (existing.specialtyFor(s.lang) != null)
                          Text(existing.specialtyFor(s.lang)!, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium?.copyWith(color: z.muted)),
                        const SizedBox(height: ZSpace.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: activeOn ? const Color(0xFFD9FBE7) : z.skeleton, borderRadius: BorderRadius.circular(999)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: activeOn ? const Color(0xFF16A34A) : z.muted)),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                !existing.active ? s['inactive'] : existing.available ? s['employeeActive'] : s['offShift'],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(color: activeOn ? const Color(0xFF067647) : z.muted, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.md),
          ],
          ZCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s['teamMainInfo'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: ZSpace.sm),
                _fieldLabel(s, s['specialistFullName'], required: true),
                TextField(
                  key: const Key('specialist-name'),
                  controller: _name,
                  maxLength: 120,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(hintText: s['specialistNameHint'], counterText: ''),
                ),
                const SizedBox(height: ZSpace.sm),
                _fieldLabel(s, s['companyPhone'], required: _inviteMode),
                TextField(
                  key: const Key('specialist-phone'),
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.phone_outlined, color: Color(0xFF7025EF)), counterText: ''),
                ),
                const SizedBox(height: ZSpace.sm),
                _fieldLabel(s, s['specialistSpecialty']),
                TextField(
                  key: const Key('specialist-specialty'),
                  controller: _specialty,
                  maxLength: 80,
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.handyman_outlined, color: Color(0xFF7025EF)), counterText: ''),
                ),
                const SizedBox(height: ZSpace.sm),
                _fieldLabel(s, s['specialistExperience']),
                TextField(
                  key: const Key('specialist-experience'),
                  controller: _experience,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(counterText: ''),
                ),
              ],
            ),
          ),
          const SizedBox(height: ZSpace.md),
          if (!editing)
            ZCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(s['proConnectionTitle'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                      IconButton(
                        key: const Key('specialist-pro-info'),
                        tooltip: s['proConnectionTitle'],
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            title: Text(s['proConnectionTitle']),
                            content: Text(s['linkHowBody']),
                            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(s['close']))],
                          ),
                        ),
                        icon: Icon(Icons.info_outline, color: z.muted, size: 20),
                      ),
                      Switch(
                        key: const Key('specialist-invite-toggle'),
                        value: _inviteMode,
                        activeThumbColor: Colors.white,
                        activeTrackColor: const Color(0xFF7025EF),
                        onChanged: _busy ? null : (v) => setState(() => _inviteMode = v),
                      ),
                    ],
                  ),
                  Text(_inviteMode ? s['proConnectionOnHint'] : s['linkHint'], style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
                ],
              ),
            )
          else ...[
            ZCard(
              child: InkWell(
                key: const Key('specialist-form-schedule'),
                borderRadius: BorderRadius.circular(18),
                onTap: _openSchedule,
                child: Padding(
                  padding: const EdgeInsets.all(ZSpace.md),
                  child: Row(
                    children: [
                      medallion(Icons.schedule_outlined),
                      const SizedBox(width: ZSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s['workScheduleTitle'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                            Text(_scheduleSummary(s) ?? '—', key: const Key('specialist-form-schedule-value'), style: theme.textTheme.bodyMedium?.copyWith(color: z.muted)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: z.muted),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: ZSpace.md),
            ZCard(
              child: Row(
                children: [
                  medallion(Icons.phone_android_outlined),
                  const SizedBox(width: ZSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s['proConnectionTitle'], style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                        Text(s['proLinkManaged'], style: theme.textTheme.bodySmall?.copyWith(color: z.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: ZSpace.sm),
                  Container(
                    key: const Key('specialist-form-link-pill'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: existing!.linked ? const Color(0xFFD9FBE7) : z.skeleton, borderRadius: BorderRadius.circular(999)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(existing.linked ? Icons.check_circle : Icons.info_outline, size: 14, color: existing.linked ? const Color(0xFF067647) : z.muted),
                      const SizedBox(width: 4),
                      Text(existing.linked ? s['linked'] : s['notLinked'], style: theme.textTheme.bodySmall?.copyWith(color: existing.linked ? const Color(0xFF067647) : z.muted, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ],
              ),
            ),
            const SizedBox(height: ZSpace.md),
            ZCard(
              child: Column(
                children: [
                  SwitchListTile(key: const Key('specialist-available'), contentPadding: EdgeInsets.zero, title: Text(s['onShift']), subtitle: Text(s['onShiftHint']), value: _available, onChanged: _active ? (v) => setState(() => _available = v) : null),
                  SwitchListTile(key: const Key('specialist-active'), contentPadding: EdgeInsets.zero, title: Text(s['employed']), subtitle: Text(s['employedHint']), value: _active, onChanged: (v) => setState(() => _active = v)),
                ],
              ),
            ),
          ],
          if (_error != null) Padding(padding: const EdgeInsets.only(top: ZSpace.sm), child: Text(_error!, key: const Key('specialist-error'), style: TextStyle(color: z.danger, fontWeight: FontWeight.w600))),
          const SizedBox(height: ZSpace.md),
          FilledButton(
            key: const Key('specialist-save'),
            onPressed: _busy ? null : _save,
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            child: Text(editing ? s['svcSaveChanges'] : _inviteMode ? s['inviteSubmit'] : s['addEmployeeSubmit']),
          ),
        ]),
      ),
    );
  }
}

/// Full-screen wrapper for [SpecialistForm] (refs 48/50): violet header over
/// the card layout, replacing the old bottom sheet at every entry point.
class SpecialistFormScreen extends StatelessWidget {
  const SpecialistFormScreen({super.key, required this.api, this.existing, this.invite = false});
  final OrdersApi api;
  final Specialist? existing;
  final bool invite;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final editing = existing != null;
    return Scaffold(
      appBar: BizAppBar(title: Text(editing ? s['employeeFormEditTitle'] : invite ? s['inviteSpecialist'] : s['employeeFormAddTitle'])),
      body: SpecialistForm(api: api, existing: existing, invite: invite),
    );
  }
}
