import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import '../realtime/live_reload.dart';
import 'specialist_day.dart';
import 'specialist_presentation.dart';
import 'strings.dart';
import 'v31_work_theme.dart';

/// Specialist sheet (V3.1 BZ-V3-047/048): one row per candidate with the day of the order as a bar and the free or
/// busy state derived from the partner bookings. Returns the picked specialist or null when closed.
Future<Specialist?> pickSpecialist(BuildContext context, List<Specialist> specialists, {required Order order, OrdersApi? api}) {
  return showModalBottomSheet<Specialist>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => V31WorkTheme(
      child: _SpecialistSheet(specialists: specialists.where((s) => s.active).toList(), order: order, api: api),
    ),
  );
}

class _SpecialistSheet extends StatefulWidget {
  const _SpecialistSheet({required this.specialists, required this.order, this.api});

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
  }

  @override
  void dispose() {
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

  (String, Color) _state(Strings s, ZV31 z, Specialist person) {
    if (_outsideSchedule.contains(person.id)) return (s['specialistOutsideSchedule'], z.warningFg);
    final until = _days.busyUntil[person.id];
    if (until != null) {
      final time = '${until.hour.toString().padLeft(2, '0')}:${until.minute.toString().padLeft(2, '0')}';
      return (s['pickBusyUntil'].replaceAll('{time}', time), z.warningFg);
    }
    if (!person.available) return (s['offShift'], z.warningFg);
    final count = _days.on(person.id).length;
    final free = s['pickFree'];
    return (count == 0 ? free : '$free · ${s['pickOrdersThatDay'].replaceAll('{n}', '$count ${activityOrdersWord(s, count)}')}', z.inkMuted);
  }

  Widget _candidate(Strings s, ZV31 z, Specialist person) {
    final selected = _selected?.id == person.id;
    final busy = _isBusy(person);
    final (state, stateColor) = _state(s, z, person);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Semantics(
        selected: selected,
        enabled: !busy,
        button: true,
        child: MergeSemantics(
          child: Material(
            key: Key('pick-${person.id}'),
            color: selected ? z.primarySoft : z.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: selected ? z.primary : z.divider, width: selected ? 1.6 : 1)),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: busy ? null : () => setState(() => _selected = person),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: selected ? z.surface : z.primarySoft, shape: BoxShape.circle),
                      child: ExcludeSemantics(
                        child: Text(specialistInitials(person.name), textScaler: TextScaler.noScaling, style: ZV31Text.subtitle.copyWith(color: z.onPrimarySoft)),
                      ),
                    ),
                    const SizedBox(width: ZSpace.sm),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(person.name, style: ZV31Text.subtitle.copyWith(color: z.ink)),
                        Text(state, style: ZV31Text.body.copyWith(color: stateColor)),
                        if (!person.linked) Text(s['notLinked'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
                      ]),
                    ),
                    const SizedBox(width: ZSpace.xs),
                    Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? z.primary : (busy ? z.divider : z.inkMuted)),
                  ]),
                  const SizedBox(height: 12),
                  ExcludeSemantics(child: SpecialistDayBar(days: _days, specialistId: person.id)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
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
              _header(s, z),
              const SizedBox(height: ZSpace.sm),
              if (candidates.length >= _searchFrom) ...[
                TextField(
                  key: const Key('pick-search'),
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: InputDecoration(hintText: s['pickSearchHint'], prefixIcon: Icon(Icons.search, color: z.inkMuted)),
                ),
                const SizedBox(height: ZSpace.sm),
              ],
              if (candidates.isEmpty)
                Text(s['noSpecialists'], key: const Key('no-specialists'))
              else if (visible.isEmpty)
                Text(s['noSpecialists'], key: const Key('pick-none'))
              else
                for (final person in visible) _candidate(s, z, person),
              if (visible.isNotEmpty)
                Text(
                  s['pickDayBar'].replaceAll('{from}', '${_days.from.toString().padLeft(2, '0')}:00').replaceAll('{to}', '${_days.to.toString().padLeft(2, '0')}:00'),
                  style: ZV31Text.caption.copyWith(color: z.inkMuted),
                ),
            ]),
          ),
          const SizedBox(height: ZSpace.sm),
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
