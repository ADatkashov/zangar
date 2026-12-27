import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'biz_colors.dart';
import 'order_brief_card.dart';
import 'specialist_current_card.dart';
import 'order_presentation.dart' show orderAddress, priceText, statusLabel;
import 'order_map_actions.dart';
import 'specialist_presentation.dart';
import 'strings.dart';
import '../realtime/live_reload.dart';

/// Full-screen specialist picker (refs 21/22): order card, search, availability
/// filters with counts, candidate cards with server stats and busy state
/// derived from the partner bookings list, pinned assign/replace actions.
/// Returns the picked specialist or null when cancelled.
Future<Specialist?> pickSpecialist(
  BuildContext context,
  List<Specialist> specialists, {
  String? assignedId,
  OrdersApi? api,
  DateTime? slot,
  Order? order,
}) {
  return Navigator.of(context).push<Specialist>(
    MaterialPageRoute<Specialist>(
      builder: (_) => _SpecialistPickerScreen(
        specialists: specialists.where((s) => s.active).toList(),
        assignedId: assignedId,
        api: api,
        slot: slot,
        order: order,
      ),
    ),
  );
}

enum _PickFilter { all, free, busy }

class _SpecialistPickerScreen extends StatefulWidget {
  const _SpecialistPickerScreen({required this.specialists, this.assignedId, this.api, this.slot, this.order});

  final List<Specialist> specialists;
  final String? assignedId;
  final OrdersApi? api;

  /// Order slot used to mark specialists who cannot take it (personal hours,
  /// overlap). Advisory only: the server refuses such an assignment regardless.
  final DateTime? slot;
  final Order? order;

  @override
  State<_SpecialistPickerScreen> createState() => _SpecialistPickerScreenState();
}

class _SpecialistPickerScreenState extends State<_SpecialistPickerScreen> with LiveReload<_SpecialistPickerScreen> {
  Specialist? _selected;
  late List<Specialist> _people = widget.specialists;
  final Set<String> _outsideSchedule = {};
  final Map<String, SpecialistStats> _stats = {};
  final Map<String, DateTime> _busyUntil = {};
  final _search = TextEditingController();
  String _query = '';
  _PickFilter _filter = _PickFilter.all;

  /// The current specialist is never offered as their own replacement.
  List<Specialist> get _candidates => [for (final x in _people) if (x.id != widget.assignedId) x];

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
    final slot = widget.slot;
    if (slot != null) await _loadAvailability(api, slot, live: true);
  }

  @override
  void initState() {
    super.initState();
    // Ref 21 preselects the first candidate; loaders below may mark them busy.
    _selected = _candidates.where((s) => s.available).firstOrNull;
    final api = widget.api;
    final slot = widget.slot;
    if (api != null && slot != null) _loadAvailability(api, slot);
    if (api != null) _loadStats(api);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadAvailability(OrdersApi api, DateTime slot, {bool live = false}) async {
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
      final duration = Duration(minutes: widget.order?.slotMinutes ?? 60);
      final slotEnd = slot.add(duration);
      final orders = await api.list();
      final busy = <String, DateTime>{};
      for (final o in orders) {
        final specialistId = o.specialistId;
        if (specialistId == null) continue;
        if (o.status == OrderStatus.completed || o.status == OrderStatus.cancelled || o.status == OrderStatus.declined) continue;
        final end = o.slot.add(Duration(minutes: o.slotMinutes ?? 60));
        if (o.slot.isBefore(slotEnd) && end.isAfter(slot)) {
          final current = busy[specialistId];
          if (current == null || end.isAfter(current)) busy[specialistId] = end;
        }
      }
      if (mounted) {
        setState(() {
          _busyUntil..clear()..addAll(busy);
          _fixSelection(live);
        });
      }
    } catch (_) {
      // busy state stays unknown; the server gate stays authoritative
    }
  }

  Future<void> _loadStats(OrdersApi api) async {
    final results = await Future.wait(_people.map((person) async {
      try {
        return (person.id, await api.specialistStats(person.id));
      } catch (_) {
        return (person.id, null);
      }
    }));
    if (!mounted) return;
    setState(() {
      for (final (id, stats) in results) {
        if (stats != null) _stats[id] = stats;
      }
    });
  }

  static bool _within(List<WorkDay> days, DateTime slot) {
    final rows = days.where((d) => d.weekday == slot.weekday);
    if (rows.isEmpty) return false;
    final t = '${slot.hour.toString().padLeft(2, '0')}:${slot.minute.toString().padLeft(2, '0')}';
    final w = rows.first;
    return t.compareTo(w.start) >= 0 && t.compareTo(w.end) < 0;
  }

  bool _isBusy(Specialist s) => !s.available || _outsideSchedule.contains(s.id) || _busyUntil.containsKey(s.id);

  /// After availability loads, a preselected candidate who turns out busy is
  /// replaced by the first free one (or none) — never kept as a silent pick.
  void _fixSelection(bool live) {
    final selected = _selected;
    if (selected != null && _isBusy(selected)) {
      _selected = live ? null : _candidates.where((s) => !_isBusy(s)).firstOrNull;
    }
  }

  bool get _replaceMode => widget.assignedId != null;

  Widget _orderCard(Strings s) {
    final order = widget.order!;
    final price = priceText(s, order);
    final pillText = order.status == OrderStatus.pending
        ? s['declineNewPill']
        : order.status == OrderStatus.confirmed && order.specialistId == null
            ? s['pickAwaitingAssignment']
            : order.status == OrderStatus.assigned || order.status == OrderStatus.accepted || order.status == OrderStatus.enRoute
                ? s['pickInWork']
                : statusLabel(s, order.status);
    return OrderBriefCard(
      key: const Key('pick-order-card'),
      title: order.serviceTitle,
      titleKey: const Key('pick-service-title'),
      price: price,
      priceKey: const Key('pick-price'),
      status: OrderPill(pillText),
      footer: OrderMapActions(order: order),
      facts: [
        OrderBriefFact(Icons.calendar_month_outlined, formatSlotRange(s, order.slot, order.slotMinutes)),
        OrderBriefFact(Icons.location_on_outlined, orderAddress(s, order)),
      ],
    );
  }

  Widget _availabilityLine(Strings s, Specialist specialist) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final outside = _outsideSchedule.contains(specialist.id);
    final busyUntil = _busyUntil[specialist.id];
    final (String text, Color dot) = outside
        ? (s['specialistOutsideSchedule'], colors.muted)
        : busyUntil != null
            ? (s['pickBusyUntil'].replaceAll('{time}', '${busyUntil.hour.toString().padLeft(2, '0')}:${busyUntil.minute.toString().padLeft(2, '0')}'), colors.muted)
            : !specialist.available
                ? (s['offShift'], colors.muted)
                : (s['pickFree'], BizColors.successStrong);
    return Row(children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: dot)),
      const SizedBox(width: 6),
      Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted))),
    ]);
  }

  Widget _ratingLine(Strings s, Specialist specialist) {
    final stats = _stats[specialist.id];
    if (stats == null || stats.ratingAvg == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final rating = ratingText(s.lang, stats.ratingAvg!);
    return Row(children: [
      const Icon(Icons.star_rounded, size: 16, color: BizColors.star),
      const SizedBox(width: 4),
      Flexible(
        child: Text('$rating (${stats.completedOrders} ${activityOrdersWord(s, stats.completedOrders)})', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
      ),
    ]);
  }

  Widget _avatar(String name, {double size = 52}) {
    final initials = specialistInitials(name);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: dark ? BizColors.brandSurfaceDark : BizColors.brandSurface, borderRadius: BorderRadius.circular(999)),
      child: Text(initials, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: BizColors.brand, fontWeight: FontWeight.w800)),
    );
  }

  Widget _radio(bool selected) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? BizColors.brand : BizColors.radioIdle, width: 2),
      ),
      child: selected
          ? Center(child: Container(width: 13, height: 13, decoration: const BoxDecoration(shape: BoxShape.circle, color: BizColors.brand)))
          : null,
    );
  }

  Widget _candidateCard(Strings s, Specialist specialist) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final selected = _selected?.id == specialist.id;
    final busy = _isBusy(specialist);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.sm),
      child: Material(
        key: Key('pick-${specialist.id}'),
        color: selected ? (dark ? BizColors.brandSurfaceDark : BizColors.brandSelected) : colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? BizColors.brand : colors.outline.withValues(alpha: 0.6), width: selected ? 1.6 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: busy ? null : () => setState(() => _selected = specialist),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
            child: Row(
              children: [
                _avatar(specialist.name, size: 44),
                const SizedBox(width: ZSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(specialist.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      _ratingLine(s, specialist),
                      _availabilityLine(s, specialist),
                      if (!specialist.linked)
                        Text(s['notLinked'], style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: ZSpace.sm),
                _radio(selected),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _currentCard(Strings s) {
    final current = _people.where((x) => x.id == widget.assignedId).firstOrNull;
    if (current == null) return const SizedBox.shrink();
    return SpecialistCurrentCard(
      name: current.name,
      avatar: _avatar(current.name),
      rating: _ratingLine(s, current),
      onReplace: () {
        final firstFree = _candidates.where((x) => !_isBusy(x)).firstOrNull;
        if (firstFree != null) setState(() => _selected = firstFree);
      },
    );
  }

  Widget _filterPill(Strings s, _PickFilter filter, String label, int count, Key key) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final selected = _filter == filter;
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.sm),
      child: Material(
        color: selected ? BizColors.brand : colors.card,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(999),
          onTap: () => setState(() => _filter = filter),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: 9),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: selected ? Colors.white : colors.ink, fontWeight: FontWeight.w700)),
              const SizedBox(width: ZSpace.xs),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: selected ? Colors.white.withValues(alpha: 0.28) : colors.skeleton, borderRadius: BorderRadius.circular(999)),
                child: Text('$count', style: theme.textTheme.bodySmall?.copyWith(color: selected ? Colors.white : colors.muted, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final colors = ZangarColors.of(context);
    final theme = Theme.of(context);
    final candidates = _candidates;
    final freeCount = candidates.where((x) => !_isBusy(x)).length;
    final busyCount = candidates.length - freeCount;
    final visible = [
      for (final specialist in candidates)
        if ((_filter == _PickFilter.all || (_filter == _PickFilter.free) == !_isBusy(specialist)) &&
            (_query.isEmpty || specialist.name.toLowerCase().contains(_query.toLowerCase())))
          specialist,
    ];
    final buttonStyle = FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)));
    final outlineStyle = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
      foregroundColor: BizColors.brand,
      side: const BorderSide(color: BizColors.brand),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
    return Scaffold(
      appBar: BizAppBar(
        title: Text(_replaceMode ? s['replace'] : s['assign']),
        subtitle: widget.order != null && widget.order!.orderNumber.isNotEmpty ? '${s['orderWord']} №${widget.order!.orderNumber}' : null,
      ),
      body: ListView(
        key: const Key('pick-screen'),
        padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.md, ZSpace.md, ZSpace.lg),
        children: [
          if (widget.order != null) ...[
            _orderCard(s),
            const SizedBox(height: ZSpace.md),
          ],
          if (_replaceMode) ...[
            _currentCard(s),
          ],
          Text(_replaceMode ? s['pickChooseNew'] : s['pickSpecialist'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: ZSpace.sm),
          TextField(
            key: const Key('pick-search'),
            controller: _search,
            onChanged: (v) => setState(() => _query = v.trim()),
            decoration: InputDecoration(
              hintText: s['pickSearchHint'],
              prefixIcon: Icon(Icons.search, color: colors.muted),
              filled: true,
              fillColor: colors.card,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: colors.outline.withValues(alpha: 0.5))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(999), borderSide: BorderSide(color: colors.outline.withValues(alpha: 0.5))),
            ),
          ),
          const SizedBox(height: ZSpace.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _filterPill(s, _PickFilter.all, s['disputeAll'], candidates.length, const Key('pick-filter-all')),
              _filterPill(s, _PickFilter.free, s['pickFreePlural'], freeCount, const Key('pick-filter-free')),
              _filterPill(s, _PickFilter.busy, s['pickBusyPlural'], busyCount, const Key('pick-filter-busy')),
            ]),
          ),
          const SizedBox(height: ZSpace.md),
          if (candidates.isEmpty)
            Text(s['noSpecialists'], key: const Key('no-specialists'))
          else if (visible.isEmpty)
            Text(s['noSpecialists'], key: const Key('pick-none'))
          else
            for (final specialist in visible) _candidateCard(s, specialist),
          if (_replaceMode) ...[
            const SizedBox(height: ZSpace.sm),
            Container(
              key: const Key('pick-replace-note'),
              padding: const EdgeInsets.symmetric(horizontal: ZSpace.md, vertical: ZSpace.sm),
              decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? BizColors.infoSurfaceDark : BizColors.infoSurface, borderRadius: BorderRadius.circular(16)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline, color: BizColors.info, size: 22),
                const SizedBox(width: ZSpace.sm),
                Expanded(child: Text(s['pickReplaceNote'], style: theme.textTheme.bodyMedium)),
              ]),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(ZSpace.md, ZSpace.sm, ZSpace.md, ZSpace.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                key: const Key('pick-confirm'),
                onPressed: _selected == null ? null : () => Navigator.pop(context, _selected),
                style: buttonStyle,
                child: Text(_replaceMode ? s['replace'] : s['assign']),
              ),
              const SizedBox(height: ZSpace.sm),
              OutlinedButton(
                key: const Key('pick-cancel'),
                onPressed: () => Navigator.pop(context),
                style: outlineStyle,
                child: Text(s['cancelPicker']),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
