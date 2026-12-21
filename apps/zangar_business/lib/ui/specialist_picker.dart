import 'package:material_ui/material_ui.dart';
import 'package:zangar_design/zangar_design.dart';

import '../orders/models.dart';
import '../orders/orders_api.dart';
import 'biz_chrome.dart';
import 'order_presentation.dart' show orderAddress, priceText, statusLabel;
import 'strings.dart';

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

class _SpecialistPickerScreenState extends State<_SpecialistPickerScreen> {
  Specialist? _selected;
  final Set<String> _outsideSchedule = {};
  final Map<String, SpecialistStats> _stats = {};
  final Map<String, DateTime> _busyUntil = {};
  final _search = TextEditingController();
  String _query = '';
  _PickFilter _filter = _PickFilter.all;

  @override
  void initState() {
    super.initState();
    // Ref 21 preselects the first candidate; loaders below may mark them busy.
    _selected = widget.specialists.where((s) => s.available).firstOrNull;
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

  Future<void> _loadAvailability(OrdersApi api, DateTime slot) async {
    // A failed load leaves candidates selectable; the server gate stays authoritative.
    final results = await Future.wait(widget.specialists.map((person) async {
      try {
        final days = await api.specialistSchedule(person.id);
        return (person.id, days.isNotEmpty && !_within(days, slot));
      } catch (_) {
        return (person.id, false);
      }
    }));
    if (!mounted) return;
    setState(() {
      _outsideSchedule.addAll([for (final (id, outside) in results) if (outside) id]);
      _fixSelection();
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
          _busyUntil.addAll(busy);
          _fixSelection();
        });
      }
    } catch (_) {
      // busy state stays unknown; the server gate stays authoritative
    }
  }

  Future<void> _loadStats(OrdersApi api) async {
    final results = await Future.wait(widget.specialists.map((person) async {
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
  void _fixSelection() {
    final selected = _selected;
    if (selected != null && _isBusy(selected)) {
      _selected = widget.specialists.where((s) => !_isBusy(s)).firstOrNull;
    }
  }

  bool get _replaceMode => widget.assignedId != null;

  String _ordersWord(Strings s, int n) {
    if (s.lang == 'kk') return s['activityOrder1'];
    if (s.lang == 'en') return n == 1 ? s['activityOrder1'] : s['activityOrder2'];
    return n % 10 == 1 && n % 100 != 11
        ? s['activityOrder1']
        : n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20)
            ? s['activityOrder2']
            : s['activityOrder5'];
  }

  Widget _orderCard(Strings s) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final order = widget.order!;
    final price = priceText(s, order);
    final pillText = order.status == OrderStatus.pending
        ? s['declineNewPill']
        : order.status == OrderStatus.confirmed && order.specialistId == null
            ? s['pickAwaitingAssignment']
            : order.status == OrderStatus.assigned || order.status == OrderStatus.accepted || order.status == OrderStatus.enRoute
                ? s['pickInWork']
                : statusLabel(s, order.status);
    return ZCard(
      key: const Key('pick-order-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
                child: const Icon(Icons.plumbing_outlined, color: Color(0xFF7025EF), size: 30),
              ),
              const SizedBox(width: ZSpace.md),
              Expanded(
                child: Text(order.serviceTitle, key: const Key('pick-service-title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: ZSpace.sm),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (price != null)
                      Text(price, key: const Key('pick-price'), maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: ZSpace.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: dark ? const Color(0xFF3A2A1A) : const Color(0xFFFDEBD7), borderRadius: BorderRadius.circular(999)),
                      child: Text(pillText, style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFFB45309), fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: ZSpace.md),
          Divider(height: 1, color: colors.outline.withValues(alpha: 0.5)),
          const SizedBox(height: ZSpace.sm),
          Row(children: [
            const Icon(Icons.calendar_month_outlined, color: Color(0xFF7025EF), size: 22),
            const SizedBox(width: ZSpace.sm),
            Expanded(child: Text(formatSlotRange(s, order.slot, order.slotMinutes), style: theme.textTheme.bodyMedium)),
          ]),
          const SizedBox(height: ZSpace.xs),
          Row(children: [
            const Icon(Icons.location_on_outlined, color: Color(0xFF7025EF), size: 22),
            const SizedBox(width: ZSpace.sm),
            Expanded(child: Text(orderAddress(Strings.of(context), order), style: theme.textTheme.bodyMedium)),
          ]),
        ],
      ),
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
                : (s['pickFree'], const Color(0xFF16A34A));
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
    final rating = stats.ratingAvg!.toStringAsFixed(1).replaceAll('.', s.lang == 'en' ? '.' : ',');
    return Row(children: [
      const Icon(Icons.star_rounded, size: 16, color: Color(0xFFFFB400)),
      const SizedBox(width: 4),
      Flexible(
        child: Text('$rating (${stats.completedOrders} ${_ordersWord(s, stats.completedOrders)})', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted)),
      ),
    ]);
  }

  Widget _avatar(String name, {double size = 52}) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty ? '?' : parts.take(2).map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: dark ? const Color(0xFF2E2350) : const Color(0xFFF1EBFF), borderRadius: BorderRadius.circular(999)),
      child: Text(initials, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xFF7025EF), fontWeight: FontWeight.w800)),
    );
  }

  Widget _radio(bool selected) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? const Color(0xFF7025EF) : const Color(0xFFB9B4C8), width: 2),
      ),
      child: selected
          ? Center(child: Container(width: 13, height: 13, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF7025EF))))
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
        color: selected ? (dark ? const Color(0xFF2E2350) : const Color(0xFFF3EFFF)) : colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? const Color(0xFF7025EF) : colors.outline.withValues(alpha: 0.6), width: selected ? 1.6 : 1),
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
    final current = widget.specialists.where((x) => x.id == widget.assignedId).firstOrNull;
    if (current == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: ZSpace.md),
      child: ZCard(
        child: Row(
          children: [
            _avatar(current.name),
            const SizedBox(width: ZSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(current.name, key: const Key('pick-current-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  _ratingLine(s, current),
                  Row(children: [
                    Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF16A34A))),
                    const SizedBox(width: 6),
                    Flexible(child: Text(s['pickInWork'], maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: colors.muted))),
                  ]),
                ],
              ),
            ),
            const SizedBox(width: ZSpace.sm),
            OutlinedButton.icon(
              key: const Key('pick-current-replace'),
              onPressed: () {
                final firstFree = widget.specialists.where((x) => !_isBusy(x)).firstOrNull;
                if (firstFree != null) setState(() => _selected = firstFree);
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF7025EF),
                side: const BorderSide(color: Color(0xFF7025EF)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                padding: const EdgeInsets.symmetric(horizontal: ZSpace.sm, vertical: ZSpace.xs),
              ),
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: Text(s['replace']),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterPill(Strings s, _PickFilter filter, String label, int count, Key key) {
    final theme = Theme.of(context);
    final colors = ZangarColors.of(context);
    final selected = _filter == filter;
    return Padding(
      padding: const EdgeInsets.only(right: ZSpace.sm),
      child: Material(
        color: selected ? const Color(0xFF7025EF) : colors.card,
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
    final freeCount = widget.specialists.where((x) => !_isBusy(x)).length;
    final busyCount = widget.specialists.length - freeCount;
    final visible = [
      for (final specialist in widget.specialists)
        if ((_filter == _PickFilter.all || (_filter == _PickFilter.free) == !_isBusy(specialist)) &&
            (_query.isEmpty || specialist.name.toLowerCase().contains(_query.toLowerCase())))
          specialist,
    ];
    final buttonStyle = FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: ZSpace.md), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)));
    final outlineStyle = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: ZSpace.md),
      foregroundColor: const Color(0xFF7025EF),
      side: const BorderSide(color: Color(0xFF7025EF)),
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
            Text(s['currentMaster'], style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: ZSpace.sm),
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
              _filterPill(s, _PickFilter.all, s['disputeAll'], widget.specialists.length, const Key('pick-filter-all')),
              _filterPill(s, _PickFilter.free, s['pickFreePlural'], freeCount, const Key('pick-filter-free')),
              _filterPill(s, _PickFilter.busy, s['pickBusyPlural'], busyCount, const Key('pick-filter-busy')),
            ]),
          ),
          const SizedBox(height: ZSpace.md),
          if (widget.specialists.isEmpty)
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
              decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E2A3D) : const Color(0xFFEDF2F9), borderRadius: BorderRadius.circular(16)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline, color: Color(0xFF2F6FED), size: 22),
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
