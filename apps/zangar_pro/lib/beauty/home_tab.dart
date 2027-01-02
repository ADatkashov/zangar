import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart' hide ProNotice;
import 'package:zangar_design/zangar_design.dart';

import '../app.dart' show proDarkTheme, proLightTheme;
import '../shell/pro_shell.dart' show ProHomeBrand;
import '../ui/pro_v31.dart';
import '../ui/slide_action.dart';
import '../ui/strings.dart' show Strings, formatDayLong;
import '../ui/today_widgets.dart' show TodayFigures, TodayRow;
import 'appointment_screen.dart' show confirmDecline;
import 'domain_switch.dart';
import 'kit.dart';
import 'strings.dart';
import 'visit_card.dart';
import 'workspaces.dart';

typedef _Home = ({ProProfile me, List<Appointment> visits, bool moved});

/// V3.1 Beauty «Сегодня» (frames `127:204093`, `127:204137`, `1486:544037`): the availability row, the visit of the
/// moment, what follows, the day's figures and its one action in the bottom zone.
class BeautyHomeTab extends StatefulWidget {
  const BeautyHomeTab({
    super.key,
    required this.beauty,
    required this.openTab,
    required this.unread,
    required this.openNotifications,
  });
  final BeautyWorkspace beauty;

  /// Switches the shell to another tab (1 bookings).
  final ValueChanged<int> openTab;
  final int unread;
  final VoidCallback openNotifications;

  @override
  State<BeautyHomeTab> createState() => _BeautyHomeTabState();
}

/// The visit of the moment and the ones after it: work under way first, else the next one from today on, else an
/// accepted one whose day has passed.
({Appointment? focus, List<Appointment> later}) _plan(List<Appointment> visits, DateTime today) {
  const open = {'assigned', 'accepted', 'in_progress'};
  final ahead = [
    for (final v in visits)
      if (open.contains(v.status) && !dateOf(v.start).isBefore(today)) v,
  ];
  final focus =
      visits.where((v) => v.status == 'in_progress').firstOrNull ??
      ahead.firstOrNull ??
      visits.where((v) => v.status == 'accepted').lastOrNull;
  return (focus: focus, later: [for (final v in ahead) if (v.id != focus?.id) v]);
}

class _BeautyHomeTabState extends State<BeautyHomeTab> {
  bool _busy = false;
  bool? _available;

  BeautyWorkspace get _beauty => widget.beauty;

  Future<_Home> _load() async {
    final (me, visits) = await beautyBoth(_beauty.api.me(), _beauty.api.appointments());
    return (me: me, visits: visits, moved: await _moved(_plan(visits, dateOf(CityTime.now())).focus));
  }

  /// Whether the newest event of a visit still to be answered is its move to another time.
  Future<bool> _moved(Appointment? visit) async {
    if (visit == null || visit.status != 'assigned') return false;
    try {
      final events = (await _beauty.api.notifications()).items.where((n) => n.appointmentId == visit.id).toList()
        ..sort((a, b) => b.id.compareTo(a.id));
      return events.firstOrNull?.action == 'reschedule';
    } on BeautyException {
      return false; // The note is extra: the visit itself is already right.
    }
  }

  Future<void> _setAvailable(bool value, Future<void> Function() reload) async {
    setState(() => _available = value);
    if (await beautyRun(context, () => _beauty.api.setAvailable(value))) await reload();
    if (mounted) setState(() => _available = null);
  }

  Future<void> _act(BuildContext context, Appointment visit, String action, Future<void> Function() reload) async {
    if (_busy) return;
    if (action == 'decline' && !await confirmDecline(context)) return;
    if (!mounted || !context.mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final declined = BeautyStrings.of(context)['declined'];
    final done = await beautyRun(context, () => _beauty.api.act(visit, action));
    // The buttons stay off until the new state is read.
    if (mounted) await reload();
    if (!mounted) return;
    setState(() => _busy = false);
    if (done && action == 'decline') messenger.showSnackBar(SnackBar(content: Text(declined)));
  }

  @override
  Widget build(BuildContext context) => Theme(
    // The tab is V3.1; the Beauty shell around it still carries the V2 theme of the other tabs.
    data: Theme.of(context).brightness == Brightness.dark ? proDarkTheme() : proLightTheme(),
    child: Builder(
      builder: (context) => Material(
        color: ZV31.of(context).bg,
        child: BeautyLoad<_Home>(load: _load, changes: _beauty.changes, header: _header(context), builder: _body),
      ),
    ),
  );

  /// The brand, the bell, the domain chip and, once the specialist is read, the availability switch. It stays over the
  /// loading and error states, so the other domain is always reachable.
  Widget _header(BuildContext context, [Widget? availability]) {
    final s = BeautyStrings.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(child: ProHomeBrand()),
              ZV31IconButton(
                key: const Key('beauty-bell'),
                glyph: ZV31Glyph.bell,
                label: s['notifications'],
                badge: widget.unread > 0,
                onPressed: widget.openNotifications,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            // The switch moves under the chip when the width or the text size leaves no room for both.
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                // A single-domain account has no chip: the switch still sits at the end.
                children: [const ProDomainChip(), ?availability],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _availability(BuildContext context, ProProfile me, Future<void> Function() reload) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final on = _available ?? me.available;
    return MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(s[on ? 'onLine' : 'offLine'], style: ZV31Text.captionStrong.copyWith(color: z.ink)),
          const SizedBox(width: 8),
          Switch(
            key: const Key('beauty-availability'),
            value: on,
            onChanged: _available == null ? (value) => _setAvailable(value, reload) : null,
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, _Home data, Future<void> Function() reload) {
    final today = dateOf(CityTime.now());
    final plan = _plan(data.visits, today);
    return LayoutBuilder(
      builder: (context, box) {
        final s = BeautyStrings.of(context);
        final z = ZV31.of(context);
        final focus = plan.focus;
        // A short screen or large text keeps the action inside the scroll, so it never covers the content.
        final pinned = box.maxHeight >= 560 && MediaQuery.textScalerOf(context).scale(10) <= 13;
        final foot = _foot(context, data.visits, today, focus, reload);
        return Column(
          children: [
            _header(context, _availability(context, data.me, reload)),
            Expanded(
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                children: [
                  if (data.me.restricted) ...[ProNotice(s['restricted']), const SizedBox(height: 8)],
                  if (data.moved && focus != null) ...[
                    ProNotice(
                      key: const Key('visit-moved'),
                      s['movedNote']
                          .replaceAll('{d}', formatDayLong(s.lang, focus.start))
                          .replaceAll('{t}', clock(focus.start)),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (focus != null)
                    _FocusCard(beauty: _beauty, visit: focus, salon: data.me.partnerName)
                  else
                    Padding(
                      key: const Key('today-empty'),
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        s['noVisitsYet'],
                        textAlign: TextAlign.center,
                        style: ZV31Text.section.copyWith(color: z.ink),
                      ),
                    ),
                  if (plan.later.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Semantics(
                      header: true,
                      child: Text(s['nextUp'], style: ZV31Text.section.copyWith(color: z.ink)),
                    ),
                    const SizedBox(height: 8),
                    for (final v in plan.later.take(3)) _later(context, s, v, today),
                  ],
                  if (!pinned) ...[const SizedBox(height: 16), foot],
                ],
              ),
            ),
            if (pinned) Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 8), child: foot),
          ],
        );
      },
    );
  }

  Widget _later(BuildContext context, BeautyStrings s, Appointment v, DateTime today) => TodayRow(
    key: Key('upcoming-${v.id}'),
    icon: Icons.schedule,
    title: [
      if (dateOf(v.start) != today) formatDayLong(s.lang, v.start),
      '${clock(v.start)} · ${v.fullTitle}',
    ].join(', '),
    subtitle: '${v.status == 'assigned' ? s['awaiting'] : s.status(v.status)} · ${price(s, v.priceFrom, v.payable)}',
    onTap: () => openVisit(context, _beauty, v.id),
  );

  /// The day's figures and under them the action of the moment.
  Widget _foot(
    BuildContext context,
    List<Appointment> visits,
    DateTime today,
    Appointment? focus,
    Future<void> Function() reload,
  ) {
    final s = BeautyStrings.of(context);
    final todays = visitsOn(visits, today);
    final active = visits.where((v) => v.status == 'accepted' || v.status == 'in_progress').length;
    final fresh = visits.where((v) => v.status == 'assigned' && !dateOf(v.start).isBefore(today)).length;
    final action = focus == null ? null : _action(context, focus, reload);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: const Key('today-figures'),
          onTap: () => widget.openTab(1),
          child: TodayFigures(
            figures: [
              ('figure-paid', price(s, false, paidSum(todays)), s['kpiPaid']),
              ('figure-active', '$active', s['kpiActive']),
              ('figure-new', '$fresh', s['kpiNew']),
              ('figure-done', '${todays.where((v) => v.status == 'completed').length}', s['figDone']),
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(height: 8), action],
      ],
    );
  }

  Widget _action(BuildContext context, Appointment visit, Future<void> Function() reload) {
    final s = BeautyStrings.of(context);
    if (visit.status == 'assigned') {
      return Row(
        children: [
          Expanded(
            flex: 2,
            child: ZV31Button(
              key: const Key('today-decline'),
              label: s['declineVisit'],
              style: ZV31ButtonStyle.secondary,
              onPressed: _busy ? null : () => _act(context, visit, 'decline', reload),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: ZV31Button(
              key: const Key('today-accept'),
              label: s['acceptVisit'],
              onPressed: _busy ? null : () => _act(context, visit, 'accept', reload),
            ),
          ),
        ],
      );
    }
    final start = visit.status == 'accepted';
    final shared = Strings.of(context);
    return SlideAction(
      key: ValueKey('today-slide-${visit.id}-${visit.status}'),
      label: s[start ? 'startVisit' : 'completeVisit'],
      tapLabel: shared['todaySlideAlternative'],
      cancelLabel: shared['slideConfirmCancel'],
      onConfirmed: _busy ? null : () => _act(context, visit, start ? 'start' : 'complete', reload),
    );
  }
}

/// The card of the visit of the moment.
class _FocusCard extends StatelessWidget {
  const _FocusCard({required this.beauty, required this.visit, required this.salon});
  final BeautyWorkspace beauty;
  final Appointment visit;
  final String salon;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final v = visit;
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return Material(
      color: z.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: z.primary, width: 1.5),
      ),
      child: InkWell(
        key: Key('visit-${v.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => openVisit(context, beauty, v.id),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [visitTag(s, v.status), Text('${v.minutes} ${s['minutes']}', style: muted)],
              ),
              // A visit of another day must say so: the time alone would read as today.
              if (dateOf(v.start) != dateOf(CityTime.now()))
                Text(formatDayLong(s.lang, v.start), style: ZV31Text.bodyStrong.copyWith(color: z.ink)),
              Text(clock(v.start), style: ZV31Text.headline.copyWith(color: z.ink)),
              Text(v.fullTitle, style: ZV31Text.subtitle.copyWith(color: z.ink)),
              Text(
                [?beauty.api.clientOf(v.id)?.name, price(s, v.priceFrom, v.payable), salon].join(' · '),
                style: muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
