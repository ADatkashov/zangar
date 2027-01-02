import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../marketing/growth_api.dart';
import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';
import 'booking_bar.dart';
import 'booking_draft.dart';
import 'confirm_screen.dart';
import 'slot_picker.dart';

/// «Когда вам удобно?»: the specialist, the day and the time of the chosen services.
class TimeScreen extends StatefulWidget {
  const TimeScreen({super.key, required this.store, required this.detail, required this.draft, required this.onDraft});
  final BeautyStore store;
  final SalonDetail detail;
  final BookingDraft draft;

  /// Keeps the salon's choices in step with the ones made here.
  final ValueChanged<BookingDraft> onDraft;

  @override
  State<TimeScreen> createState() => _TimeScreenState();
}

class _TimeScreenState extends State<TimeScreen> {
  late BookingDraft _draft = widget.draft;

  /// Masters who can take every chosen service, as the server says; null until it has.
  Set<String>? _able;

  /// Why the chosen time was lost, as a message key.
  String? _lost;

  /// The chosen day has no free time: V3.1 127:104919 draws no total then.
  bool _dayFull = false;

  /// Bumped to make the picker re-read the times after a taken slot.
  int _slotsVersion = 0;

  String get _salonId => widget.detail.salon.id;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAble());
  }

  Future<void> _loadAble() async {
    try {
      final able = await widget.store.api.bookableMasters(_salonId, _draft.ids);
      if (!mounted) return;
      setState(() => _able = able);
      final chosen = _draft.master;
      if (chosen != null && !able.contains(chosen.id)) _set(_draft.withMaster(null));
    } on BeautyException {
      // All masters stay offered; the slots answer for the chosen one is still authoritative.
    }
  }

  void _set(BookingDraft draft) {
    setState(() => _draft = draft);
    widget.onDraft(draft);
  }

  Future<void> _book() async {
    reportMarketingEvent(signedInGrowthOf(context), 'booking_started',
        dedupeKey: marketingEventKey('bs'), props: {'service': _draft.ids.first}, service: beautyDirection);
    final result = await Navigator.of(context).push<String>(MaterialPageRoute<String>(
      builder: (_) => ConfirmScreen(store: widget.store, salon: widget.detail.salon, draft: _draft),
    ));
    if (!mounted || result == null) return;
    // The chosen time was lost: show why and offer the current ones.
    _set(_draft.withSlot(null));
    setState(() {
      _lost = result;
      _slotsVersion++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final slot = _draft.slot;
    final price = priceText(s, _draft.price, from: _draft.priceFrom);
    return BeautyPage(
      bottom: (context) => _dayFull ? null : BookingBar(
        price: price,
        meta: slot == null ? minutesText(s, _draft.minutes) : visitTimeText(s, slot.start),
        action: BeautyButton(key: const Key('booking-book'), label: s['beBook'], onPressed: _draft.complete ? _book : null),
      ),
      builder: (context) => Column(children: [
        beautyAppBar(context, s['beWhen'], s['detailsBack']),
        Expanded(child: _body(context, price)),
      ]),
    );
  }

  Widget _body(BuildContext context, String price) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    final salon = widget.detail.salon;
    final masters = [for (final m in widget.detail.masters) if (_able?.contains(m.id) ?? true) m];
    return ListView(key: const Key('time-page'), padding: const EdgeInsets.only(bottom: 24), children: [
      if (_lost != null) Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 8), child: ZV31Banner(
          tone: ZV31Tone.warning,
          glyph: ZV31Glyph.alert,
          title: _lost == 'beSlotTaken' ? s['beSlotTakenTitle'] : null,
          text: s[_lost == 'beSlotTaken' ? 'beSlotTakenBody' : _lost!],
        )),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: Row(children: [
          BeautyPhoto(url: salon.photoUrl ?? salon.logoUrl, cacheKey: 'salon-${salon.id}', width: 56, height: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_draft.services.map((o) => o.title).join(', '), style: ZV31Text.subtitle.copyWith(color: z.ink)),
              Text('${minutesText(s, _draft.minutes)} · $price', style: muted),
            ]),
          ),
        ]),
      ),
      if (widget.detail.masters.isNotEmpty) ...[
        beautySectionTitle(context, s['beMasterLabel']),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(spacing: 8, children: [
            BeautyChip(key: const Key('master-any'), label: s['beAnyMaster'], selected: _draft.master == null, onTap: () => _set(_draft.withMaster(null))),
            for (final m in masters) BeautyChip(key: Key('master-${m.id}'), label: m.name, selected: _draft.master?.id == m.id, onTap: () => _set(_draft.withMaster(m))),
          ]),
        ),
      ],
      beautySectionTitle(context, s['beDateTime']),
      SlotPicker(
        key: ValueKey(_slotsVersion),
        load: (day) => widget.store.api.slots(_salonId, _draft.ids, day, specialistId: _draft.master?.id),
        next: () => widget.store.api.nextSlot(_salonId, _draft.ids, specialistId: _draft.master?.id),
        serviceIds: _draft.ids,
        specialistId: _draft.master?.id,
        selected: _draft.slot,
        openWeekdays: widget.detail.hours.isEmpty ? null : {for (final h in widget.detail.hours) h.weekday},
        onSelected: (slot) => _set(_draft.withSlot(slot)),
        onDayFull: (full) => setState(() => _dayFull = full),
      ),
      if (!_dayFull) ...[
        if (_draft.priceFrom) Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: Text(s['beFromNote'], style: muted)),
        Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: BeautyNote(text: s['bePayNote'])),
      ],
    ]);
  }
}
