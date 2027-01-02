import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart' hide ProNotice;
import 'package:zangar_design/zangar_design.dart';

import '../ui/pro_v31.dart';
import '../ui/slide_action.dart';
import '../ui/strings.dart' show Strings, formatDayLong;
import 'kit.dart';
import 'strings.dart';
import 'visit_card.dart';
import 'workspaces.dart';

typedef _Detail = ({Appointment visit, ProClient? client, String salon, String? address});

/// One visit (Figma V3.1 `127:204180`, `167:292881`, `127:204202`, `127:204213`, `127:204222`) with the specialist's
/// actions of the server: accept, decline, start, complete. There is no cancellation by the specialist.
class BeautyAppointmentScreen extends StatefulWidget {
  const BeautyAppointmentScreen({super.key, required this.beauty, required this.id});
  final BeautyWorkspace beauty;
  final String id;

  @override
  State<BeautyAppointmentScreen> createState() => _BeautyAppointmentScreenState();
}

class _BeautyAppointmentScreenState extends State<BeautyAppointmentScreen> {
  final _changes = BeautyChanges();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // A push or an action elsewhere may have changed this visit: read it again.
    widget.beauty.changes.addListener(_changes.bump);
  }

  @override
  void dispose() {
    widget.beauty.changes.removeListener(_changes.bump);
    _changes.dispose();
    super.dispose();
  }

  Future<_Detail> _load() async {
    final (visit, me) = await beautyBoth(widget.beauty.api.appointment(widget.id), widget.beauty.api.me());
    String? address;
    try {
      address = (await widget.beauty.api.salon(me.partnerId)).address;
    } on BeautyException {
      // The salon name alone is still true.
    }
    return (visit: visit, client: widget.beauty.api.clientOf(visit.id), salon: me.partnerName, address: address);
  }

  Future<void> _act(BuildContext context, Appointment visit, String action, Future<void> Function() reload) async {
    if (_busy) return;
    final s = BeautyStrings.of(context);
    // Completion is confirmed by the slide itself, or by the dialog of its non-drag alternative.
    if (action == 'decline' && !await confirmDecline(context)) return;
    if (!mounted || !context.mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final done = await beautyRun(context, () => widget.beauty.api.act(visit, action));
    // The other screens refresh; this one reads once and keeps its buttons off until it shows the new state.
    widget.beauty.changes.removeListener(_changes.bump);
    widget.beauty.changes.bump();
    if (mounted) {
      widget.beauty.changes.addListener(_changes.bump);
      if (action != 'decline' || !done) await reload();
    }
    if (!mounted || !context.mounted) return;
    setState(() => _busy = false);
    // A declined visit is no longer the specialist's: leave the screen.
    if (done && action == 'decline') {
      messenger.showSnackBar(SnackBar(content: Text(s['declined'])));
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => ProV31(
    child: Builder(
      builder: (context) => Scaffold(
        backgroundColor: ZV31.of(context).bg,
        body: BeautyLoad<_Detail>(
          load: _load,
          changes: _changes,
          header: const _Bar(),
          builder: (context, data, reload) => Column(
            children: [
              _Bar(number: data.visit.number),
              Expanded(child: _Content(data: data)),
              _Actions(visit: data.visit, busy: _busy, onAct: (v, a) => _act(context, v, a, reload)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// V3.1 «Confirm decline» (`127:204195`).
Future<bool> confirmDecline(BuildContext context) {
  final s = BeautyStrings.of(context);
  return ZV31Dialog.show(
    context,
    title: s['declineTitle'],
    body: s['declineBody'],
    action: s['declineVisit'],
    back: s['keep'],
    destructive: true,
  );
}

class _Bar extends StatelessWidget {
  const _Bar({this.number});
  final String? number;

  @override
  Widget build(BuildContext context) => ZV31AppBar.back(
    key: const Key('beauty-back'),
    title: number == null ? '' : BeautyStrings.of(context)['visitTitle'].replaceAll('{n}', number!),
    backLabel: MaterialLocalizations.of(context).backButtonTooltip,
    onBack: () => Navigator.maybePop(context),
  );
}

class _Content extends StatelessWidget {
  const _Content({required this.data});
  final _Detail data;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final v = data.visit;
    final running = v.status == 'in_progress';
    final completed = v.status == 'completed';
    final missed = const {'cancelled', 'declined', 'no_show'}.contains(v.status);
    final upcoming = !running && !completed && !missed;
    final total = price(s, v.priceFrom && v.agreedPrice == null, v.payable);
    final when = '${formatDayLong(s.lang, v.start)}, ${clock(v.start)}';
    return BeautyList(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Align(alignment: AlignmentDirectional.centerStart, child: visitTag(s, v.status)),
        const SizedBox(height: 8),
        if (running) ...[
          Text(clock(v.start), style: ZV31Text.display.copyWith(color: z.ink)),
          const SizedBox(height: 8),
          Text(v.fullTitle, style: ZV31Text.title.copyWith(color: z.ink)),
        ] else
          Text(v.fullTitle, style: ZV31Text.headline.copyWith(color: z.ink)),
        const SizedBox(height: 8),
        if (upcoming)
          ZV31ListRow(icon: ZV31Glyph.calendar, title: when, subtitle: _length(s, v)),
        if (completed) ZV31ListRow(icon: ZV31Glyph.calendar, title: '$when–${clock(v.end)}'),
        if ((upcoming || running) && data.client != null) _client(s, data.client!, running),
        if (upcoming) ...[
          ZV31ListRow(icon: ZV31Glyph.mapPin, title: data.salon, subtitle: data.address),
          for (final item in _items(v))
            ZV31SummaryLine(label: item.title, value: price(s, item.priceFrom, item.price)),
        ],
        if (!missed) ...[
          // The frames draw no discount line; without it the total would not add up to the lines above.
          if (v.discount > 0)
            ZV31SummaryLine(
              key: const Key('visit-discount'),
              label: s['promoDiscount'].replaceAll('{d}', price(s, false, v.discount)).replaceAll('{c}', v.promoCode ?? ''),
              value: '−${price(s, false, v.discount)}',
            ),
          ZV31SummaryLine(
            label: s[running || v.agreedPrice != null ? 'cost' : (completed ? 'listPriceShort' : 'listPrice')],
            value: total,
            total: true,
          ),
        ],
        const SizedBox(height: 4),
        if (v.status == 'assigned') ProNotice(s['declineHint']),
        if (completed) ProNotice(s[isPaid(v) ? 'paidNote' : 'completedNote']),
        if (missed)
          ZV31Banner(
            tone: ZV31Tone.warning,
            glyph: ZV31Glyph.alert,
            title: s['closedTitle'],
            text: s['closed_${v.status}'],
          ),
      ],
    );
  }

  /// «90 мин + буфер»; the buffer is named only when the visit has one.
  static String _length(BeautyStrings s, Appointment v) =>
      '${v.minutes} ${s['minutes']}${v.items.any((i) => i.buffer > 0) ? ' + ${s['buffer']}' : ''}';

  /// The visit's services; an older answer without them still names the booked service.
  static List<VisitItem> _items(Appointment v) =>
      v.items.isNotEmpty ? v.items : [VisitItem(v.serviceId, v.title, v.priceFrom, v.price, v.minutes, 0)];

  Widget _client(BeautyStrings s, ProClient client, bool running) => ZV31ListRow(
    key: const Key('client'),
    icon: ZV31Glyph.user,
    title: client.name ?? s['client'],
    subtitle: client.salonEntry
        ? s['salonEntry']
        : client.typedBySalon
        ? s['contactTyped']
        : running
        ? s['client']
        : null,
  );
}

class _Actions extends StatelessWidget {
  const _Actions({required this.visit, required this.busy, required this.onAct});
  final Appointment visit;
  final bool busy;
  final Future<void> Function(Appointment, String) onAct;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final Widget primary;
    switch (visit.status) {
      case 'assigned' || 'accepted':
        final action = visit.status == 'assigned' ? 'accept' : 'start';
        primary = ZV31Button(
          key: Key('act-$action'),
          label: s[action == 'accept' ? 'acceptVisit' : 'startVisit'],
          onPressed: busy ? null : () => onAct(visit, action),
        );
      case 'in_progress':
        final shared = Strings.of(context);
        primary = SlideAction(
          key: const Key('act-complete'),
          label: s['completeVisit'],
          tapLabel: shared['todaySlideAlternative'],
          cancelLabel: shared['slideConfirmCancel'],
          onConfirmed: busy ? null : () => onAct(visit, 'complete'),
        );
      default:
        return const SizedBox.shrink();
    }
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            primary,
            // An accepted visit keeps the way back to the salon, which its frame does not draw.
            if (visit.status == 'assigned' || visit.status == 'accepted') ...[
              const SizedBox(height: 8),
              ZV31Button(
                key: const Key('act-decline'),
                label: s['declineVisit'],
                style: ZV31ButtonStyle.text,
                onPressed: busy ? null : () => onAct(visit, 'decline'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
