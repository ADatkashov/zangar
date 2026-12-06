import 'package:material_ui/material_ui.dart';

import '../booking/models.dart';
import '../booking/scope.dart';
import 'components.dart';
import '../shell/scope.dart';
import 'review_screen.dart';
import 'strings.dart';
import 'strings_booking.dart';
import 'theme.dart';

/// Date, time and address. Slots are asked from the server per day; an unavailable slot stays visible, marked "Занято".
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, required this.offer, this.initial});
  final ServiceOffer offer;
  final BookingDraft? initial;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  final _street = TextEditingController();
  final _apt = TextEditingController();
  final _note = TextEditingController();
  late DateTime _day;
  DateTime? _slot;
  Future<List<TimeSlot>>? _slots;
  bool _streetMissing = false;
  bool _init = false;

  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    if (d != null) {
      _street.text = d.street;
      _apt.text = d.apartment;
      _note.text = d.comment;
      _slot = d.slot;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final n = BookingScope.of(context).now();
    _day = widget.initial == null ? DateTime(n.year, n.month, n.day) : DateTime(_slot!.year, _slot!.month, _slot!.day);
    _loadSlots();
  }

  @override
  void dispose() {
    _street.dispose();
    _apt.dispose();
    _note.dispose();
    super.dispose();
  }

  void _loadSlots() {
    final f = BookingScope.of(context).catalog.slots(widget.offer.id, _day);
    f.then<void>((_) {}, onError: (Object _) {}); // subscribed by the FutureBuilder; avoids an "unhandled" report
    _slots = f;
  }

  void _next() {
    if (_street.text.trim().isEmpty) {
      setState(() => _streetMissing = true);
      return;
    }
    final draft = BookingDraft(
      service: widget.offer,
      slot: _slot!,
      street: _street.text,
      apartment: _apt.text,
      comment: _note.text,
    );
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReviewScreen(draft: draft)));
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final t = Theme.of(context).textTheme;
    final today = BookingScope.of(context).now();
    final days = [for (var i = 0; i < 7; i++) DateTime(today.year, today.month, today.day + i)];
    return Scaffold(
      appBar: AppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(ZSpace.md, 0, ZSpace.md, ZSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s['whenWhere'], style: t.headlineMedium),
          const SizedBox(height: ZSpace.md),
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(76) + 8,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: days.length,
              separatorBuilder: (_, _) => const SizedBox(width: ZSpace.sm),
              itemBuilder: (_, i) {
                final d = days[i];
                return DayChip(
                  key: Key('day-$i'),
                  weekday: weekdayShort(s.lang, d),
                  day: '${d.day}',
                  selected: d == _day,
                  onTap: () => setState(() {
                    _day = d;
                    _slot = null;
                    _loadSlots();
                  }),
                );
              },
            ),
          ),
          const SizedBox(height: ZSpace.lg),
          Text(s['time'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          FutureBuilder<List<TimeSlot>>(
            future: _slots,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Row(key: Key('slots-loading'), children: [SkeletonBlock(width: 90, height: 56), SizedBox(width: 8), SkeletonBlock(width: 90, height: 56), SizedBox(width: 8), SkeletonBlock(width: 90, height: 56)]);
              }
              if (snap.hasError) {
                return StateMessage(
                  key: const Key('slots-error'),
                  icon: Icons.wifi_off,
                  title: s['loadFailedTitle'],
                  body: s['loadFailedBody'],
                  actionLabel: s['retryLoad'],
                  onAction: () => setState(_loadSlots),
                );
              }
              final slots = snap.data!;
              if (slots.isEmpty) return Text(s['noSlots'], key: const Key('slots-empty'));
              final picked = _slot;
              final pickedGone = picked != null && slots.any((e) => e.start == picked && !e.available);
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                LayoutBuilder(builder: (context, c) {
                  final w = (c.maxWidth - 2 * ZSpace.sm) / 3;
                  return Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
                    for (final sl in slots)
                      SizedBox(
                        width: w,
                        child: TimeSlotChip(
                          key: Key('slot-${formatTime(sl.start)}'),
                          label: formatTime(sl.start),
                          selected: sl.start == _slot && sl.available,
                          available: sl.available,
                          busyLabel: s['busy'],
                          onTap: () => setState(() => _slot = sl.start),
                        ),
                      ),
                  ]);
                }),
                if (pickedGone) Padding(padding: const EdgeInsets.only(top: ZSpace.sm), child: Text(s['busyHint'], key: const Key('busy-hint'))),
              ]);
            },
          ),
          const SizedBox(height: ZSpace.lg),
          Text(s['rowAddress'], style: t.titleMedium),
          const SizedBox(height: ZSpace.sm),
          ListenableBuilder(
            listenable: ShellScope.of(context).addresses,
            builder: (context, _) {
              final saved = ShellScope.of(context).addresses.items;
              if (saved.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: ZSpace.md),
                child: Wrap(spacing: ZSpace.sm, runSpacing: ZSpace.sm, children: [
                  for (final a in saved)
                    ActionChip(
                      key: Key('use-address-${a.id}'),
                      avatar: const Icon(Icons.location_on_outlined, size: 18),
                      label: Text(a.label.isNotEmpty ? a.label : a.street),
                      onPressed: () => setState(() {
                        _street.text = a.street;
                        _apt.text = a.apartment;
                        _streetMissing = false;
                      }),
                    ),
                ]),
              );
            },
          ),
          TextField(
            key: const Key('street'),
            controller: _street,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _streetMissing ? setState(() => _streetMissing = false) : null,
            decoration: InputDecoration(labelText: s['street'], helperText: s['city'], errorText: _streetMissing ? s['streetRequired'] : null),
          ),
          const SizedBox(height: ZSpace.md),
          TextField(key: const Key('apartment'), controller: _apt, textInputAction: TextInputAction.next, decoration: InputDecoration(labelText: s['apartment'])),
          const SizedBox(height: ZSpace.md),
          TextField(key: const Key('note'), controller: _note, minLines: 2, maxLines: 4, decoration: InputDecoration(labelText: s['commentField'])),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(ZSpace.md),
          child: FilledButton(key: const Key('check-request'), onPressed: _slot == null ? null : _next, child: Text(s['checkRequest'])),
        ),
      ),
    );
  }
}
