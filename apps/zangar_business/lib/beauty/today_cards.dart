import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_screen.dart';

/// A booking that waits for the salon: confirm or decline right here, or open it.
class WaitingCard extends StatefulWidget {
  const WaitingCard({super.key, required this.api, required this.visit, required this.reload});
  final BeautyApi api;
  final Appointment visit;
  final Future<void> Function() reload;

  @override
  State<WaitingCard> createState() => _WaitingCardState();
}

class _WaitingCardState extends State<WaitingCard> {
  bool _busy = false;

  Future<void> _run(String endpoint) async {
    final s = BeautyStrings.of(context);
    if (endpoint == 'decline' &&
        !await beautyConfirm(context, title: s['declineAsk'], body: s['irreversible'], action: s['decline'], keep: s['keep'])) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    await beautyRun(context,
        () => endpoint == 'confirm' ? widget.api.confirm(widget.visit) : widget.api.act(widget.visit, endpoint));
    if (!mounted) return;
    setState(() => _busy = false);
    await widget.reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZV31.of(context);
    final v = widget.visit;
    final when = DateUtils.isSameDay(v.start, CityTime.now())
        ? s['today']
        : MaterialLocalizations.of(context).formatShortMonthDay(v.start);
    return ZV31OrderCard(
      key: Key('booking-${v.id}'),
      status: ZV31StatusTag(s['newBooking'], tone: ZV31Tone.warning),
      time: s['s_pending'],
      title: v.fullTitle,
      price: visitPrice(s, v.priceFrom && v.agreedPrice == null, v.payable),
      meta: ['$when ${clock(v.start)}', v.specialistName ?? s['noMaster'], ?v.clientName].join(' · '),
      onTap: () async {
        await Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: widget.api, id: v.id)));
        await widget.reload();
      },
      actions: [
        OutlinedButton(
          key: Key('today-decline-${v.id}'),
          style: OutlinedButton.styleFrom(foregroundColor: z.ink),
          onPressed: _busy ? null : () => _run('decline'),
          child: Text(s['decline'], textAlign: TextAlign.center),
        ),
        FilledButton(
          key: Key('today-confirm-${v.id}'),
          onPressed: _busy ? null : () => _run('confirm'),
          child: Text(s['confirm'], textAlign: TextAlign.center),
        ),
      ],
    );
  }
}

/// Four real counts of the day in one strip; the last one opens finance.
class DayFigures extends StatelessWidget {
  const DayFigures({super.key, required this.figures, this.onPaid});
  final List<(String, String, bool)> figures;
  final VoidCallback? onPaid;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    Widget cell(int i) {
      final (value, label, warn) = figures[i];
      return InkWell(
        key: Key('figure-$i'),
        onTap: i == figures.length - 1 ? onPaid : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: MergeSemantics(
            child: Column(children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: ZV31Text.section.copyWith(color: warn ? z.warningFg : z.ink)),
              ),
              Text(label, textAlign: TextAlign.center, style: ZV31Text.caption.copyWith(color: z.inkMuted)),
            ]),
          ),
        ),
      );
    }

    return Material(
      color: z.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusCard), side: BorderSide(color: z.divider)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < figures.length; i++) Expanded(flex: i == figures.length - 1 ? 3 : 2, child: cell(i)),
      ]),
    );
  }
}
