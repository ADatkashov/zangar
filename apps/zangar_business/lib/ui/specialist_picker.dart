import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'accept_flow.dart';
import 'specialist_candidate.dart';
import 'specialist_day.dart';
import 'strings.dart';
import 'v31_work_theme.dart';

/// Specialist sheet (V3.1 BZ-V3-047/048): one row per candidate with the day of the order as a bar and the free or
/// busy state derived from the partner bookings. Returns the picked specialist or null when closed.
Future<Specialist?> pickSpecialist(BuildContext context, List<Specialist> specialists, {required Order order, OrdersApi? api, AcceptFlow? flow}) {
  return showModalBottomSheet<Specialist>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // An accept in flight must finish before the sheet goes.
    isDismissible: flow == null,
    enableDrag: flow == null,
    backgroundColor: Colors.transparent,
    builder: (_) => V31WorkTheme(
      child: ListenableBuilder(
        listenable: flow ?? const AlwaysStoppedAnimation(0),
        builder: (_, _) => PopScope(
          canPop: flow?.stage != AcceptStage.sending,
          child: _SpecialistSheet(specialists: specialists.where((s) => s.active).toList(), order: order, api: api, flow: flow),
        ),
      ),
    ),
  );
}

class _SpecialistSheet extends StatefulWidget {
  const _SpecialistSheet({required this.specialists, required this.order, this.api, this.flow});

  /// Set when the sheet also takes the request (BZ-V3-040).
  final AcceptFlow? flow;

  final List<Specialist> specialists;
  final Order order;
  final OrdersApi? api;

  @override
  State<_SpecialistSheet> createState() => _SpecialistSheetState();
}

class _SpecialistSheetState extends State<_SpecialistSheet> with LiveReload<_SpecialistSheet> {
  Specialist? _selected;
  late List<Specialist> _people = widget.specialists;
  final Set<String> _outsideSchedule = {};
  SpecialistDays _days = SpecialistDays.empty;
  final _search = TextEditingController();
  String _query = '';

  /// A team this small is read at a glance; a longer one gets the name search.
  static const _searchFrom = 6;

  /// The current specialist is never offered as their own replacement.
  List<Specialist> get _candidates => [for (final x in _people) if (x.id != widget.order.specialistId) x];

  @override
  Set<String> get liveTopics => const {RealtimeTopics.order, RealtimeTopics.availability, RealtimeTopics.membership};

  /// A pick that became busy or left the team is cleared, never silently swapped for another person.
  @override
  Future<void> liveReload() async {
    final api = widget.api;
    if (api == null) return;
    final people = (await api.specialists()).where((p) => p.active).toList();
    if (!mounted) return;
    final chosen = _selected?.id;
    setState(() {
      _people = people;
      _selected = _candidates.where((p) => p.id == chosen).firstOrNull;
    });
    await _loadAvailability(api, live: true);
  }

  @override
  void initState() {
    super.initState();
    // The first candidate is preselected; the loader below may mark them busy.
    _selected = _candidates.where((s) => s.available).firstOrNull;
    final api = widget.api;
    if (api != null) _loadAvailability(api);
    widget.flow?.addListener(_onFlow);
  }

  void _onFlow() {
    final refused = widget.flow?.refusedId;
    if (widget.flow?.stage != AcceptStage.assignFailed || _selected?.id != refused) return;
    setState(() => _selected = _candidates.where((p) => p.id != refused && !_isBusy(p)).firstOrNull);
  }

  @override
  void dispose() {
    widget.flow?.removeListener(_onFlow);
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadAvailability(OrdersApi api, {bool live = false}) async {
    final slot = widget.order.slot;
    // A failed load leaves candidates selectable; the server gate stays authoritative.
    final results = await Future.wait(_people.map((person) async {
      try {
        final days = await api.specialistSchedule(person.id);
        return (person.id, days.isNotEmpty && !_within(days, slot));
      } catch (_) {
        return (person.id, false);
      }
    }));
    if (!mounted) return;
    setState(() {
      _outsideSchedule..clear()..addAll([for (final (id, outside) in results) if (outside) id]);
      _fixSelection(live);
    });
    try {
      final days = SpecialistDays.of(await api.list(), widget.order);
      if (!mounted) return;
      setState(() {
        _days = days;
        _fixSelection(live);
      });
    } catch (_) {
      // busy state stays unknown; the server gate stays authoritative
    }
  }

  static bool _within(List<WorkDay> days, DateTime slot) {
    final rows = days.where((d) => d.weekday == slot.weekday);
    if (rows.isEmpty) return false;
    final t = '${slot.hour.toString().padLeft(2, '0')}:${slot.minute.toString().padLeft(2, '0')}';
    final w = rows.first;
    return t.compareTo(w.start) >= 0 && t.compareTo(w.end) < 0;
  }

  bool _isBusy(Specialist s) => !s.available || _outsideSchedule.contains(s.id) || _days.busyUntil.containsKey(s.id);

  /// After availability loads, a preselected candidate who turns out busy is
  /// replaced by the first free one (or none) — never kept as a silent pick.
  void _fixSelection(bool live) {
    final selected = _selected;
    if (selected != null && _isBusy(selected)) {
      _selected = live ? null : _candidates.where((s) => !_isBusy(s)).firstOrNull;
    }
  }

  bool get _replaceMode => widget.order.specialistId != null;

  String _subtitle(Strings s) {
    final current = _people.where((x) => x.id == widget.order.specialistId).firstOrNull;
    final when = formatSlotRange(s, widget.order.slot, widget.order.slotMinutes);
    return current == null ? '${widget.order.serviceTitle} · $when' : '${s['pickNow'].replaceAll('{name}', current.name)} · $when';
  }

  Widget _header(Strings s, ZV31 z) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: Text(s[_replaceMode ? 'replace' : 'assign'], style: ZV31Text.title.copyWith(color: z.ink))),
        const SizedBox(height: 2),
        Text(_subtitle(s), key: _replaceMode ? const Key('pick-current-name') : null, style: ZV31Text.body.copyWith(color: z.inkMuted)),
      ]),
    ),
    const SizedBox(width: ZSpace.xs),
    IconButton(
      key: const Key('pick-cancel'),
      tooltip: s['cancelPicker'],
      onPressed: () => Navigator.pop(context),
      style: IconButton.styleFrom(backgroundColor: z.surfaceAlt, fixedSize: const Size(48, 48)),
      icon: Icon(Icons.close, color: z.ink),
    ),
  ]);

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final flow = widget.flow;
    final expired = flow?.stage == AcceptStage.expired;
    final candidates = _candidates;
    final matching = [
      for (final person in candidates)
        if (_query.isEmpty || person.name.toLowerCase().contains(_query.toLowerCase())) person,
    ];
    // Free people first, each group in the team's order.
    final visible = [...matching.where((p) => !_isBusy(p)), ...matching.where(_isBusy)];
    return Material(
      key: const Key('pick-screen'),
      color: z.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, ZSpace.xs, 20, ZSpace.md + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: z.divider, borderRadius: BorderRadius.circular(999)))),
          const SizedBox(height: ZSpace.sm),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              if (flow == null) _header(s, z) else AcceptHeader(flow: flow, onClose: flow.stage == AcceptStage.sending ? null : () => Navigator.pop(context)),
              const SizedBox(height: ZSpace.sm),
              if (expired)
                const SizedBox.shrink()
              else if (candidates.length >= _searchFrom) ...[
                TextField(
                  key: const Key('pick-search'),
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: InputDecoration(hintText: s['pickSearchHint'], prefixIcon: Icon(Icons.search, color: z.inkMuted)),
                ),
                const SizedBox(height: ZSpace.sm),
              ],
              if (expired)
                const SizedBox.shrink()
              else if (candidates.isEmpty)
                Text(s['noSpecialists'], key: const Key('no-specialists'))
              else if (visible.isEmpty)
                Text(s['noSpecialists'], key: const Key('pick-none'))
              else
                for (final person in visible)
                  SpecialistCandidate(
                    person: person,
                    days: _days,
                    selected: _selected?.id == person.id,
                    busy: _isBusy(person),
                    outsideSchedule: _outsideSchedule.contains(person.id),
                    onTap: _isBusy(person) || flow?.stage == AcceptStage.sending ? null : () => setState(() => _selected = person),
                  ),
              if (!expired && visible.isNotEmpty)
                Text(
                  s['pickDayBar'].replaceAll('{from}', '${_days.from.toString().padLeft(2, '0')}:00').replaceAll('{to}', '${_days.to.toString().padLeft(2, '0')}:00'),
                  style: ZV31Text.caption.copyWith(color: z.inkMuted),
                ),
            ]),
          ),
          const SizedBox(height: ZSpace.sm),
          if (flow != null)
            AcceptActions(flow: flow, selected: _selected)
          else
            FilledButton(
              key: const Key('pick-confirm'),
              onPressed: _selected == null ? null : () => Navigator.pop(context, _selected),
              child: Text(s[_replaceMode ? 'replace' : 'assign'], textAlign: TextAlign.center),
            ),
        ]),
      ),
    );
  }
}
