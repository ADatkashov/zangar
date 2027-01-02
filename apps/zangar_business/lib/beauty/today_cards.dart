import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_screen.dart';

/// A booking that waits for the salon: confirm or decline right here, or open it.
class WaitingCard extends StatefulWidget {
  const WaitingCard({super.key, required this.api, required this.visit, required this.reload, this.freeMaster});
  final BeautyApi api;
  final Appointment visit;
  final Future<void> Function() reload;

  /// The specialist's first name when the salon's data shows them free then; null says nothing.
  final String? freeMaster;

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
    final lang = Localizations.localeOf(context).languageCode;
    final when = DateUtils.isSameDay(v.start, CityTime.now()) ? s['today'] : zDayMonth(v.start, lang);
    final title = ZV31Text.subtitle.copyWith(color: z.ink);
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    const size = Size(48, 48);
    const padding = EdgeInsets.symmetric(horizontal: 8);
    final decline = OutlinedButton(
      key: Key('today-decline-${v.id}'),
      style: OutlinedButton.styleFrom(foregroundColor: z.ink, minimumSize: size, padding: padding),
      onPressed: _busy ? null : () => _run('decline'),
      child: Text(s['decline'], textAlign: TextAlign.center),
    );
    final confirm = FilledButton(
      key: Key('today-confirm-${v.id}'),
      style: FilledButton.styleFrom(minimumSize: size, padding: padding),
      onPressed: _busy ? null : () => _run('confirm'),
      child: Text(s['confirm'], textAlign: TextAlign.center),
    );
    return Material(
      key: Key('booking-${v.id}'),
      color: z.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(z.radiusCard), side: BorderSide(color: z.divider)),
      child: InkWell(
        onTap: () async {
          await Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => BookingScreen(api: widget.api, id: v.id)));
          await widget.reload();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [ZV31StatusTag(s['newBooking'], tone: ZV31Tone.warning), Text(s['s_pending'], style: muted)],
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(v.fullTitle, style: title),
                Text(visitPrice(s, v.priceFrom && v.agreedPrice == null, v.payable), style: title),
              ],
            ),
            Text(['$when ${clock(v.start)}', v.specialistName ?? s['unassigned'], ?v.clientName].join(' · '), style: muted),
            if (widget.freeMaster case final name?)
              Container(
                key: const Key('waiting-free'),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: z.surfaceAlt, borderRadius: BorderRadius.circular(z.radiusControl)),
                child: Row(spacing: 8, children: [
                  ZV31Icon(ZV31Glyph.user, size: 18, color: z.primary),
                  Expanded(
                    child: Text(s['freeThen'].replaceFirst('{name}', name),
                        style: ZV31Text.captionStrong.copyWith(color: z.ink)),
                  ),
                ]),
              ),
            if (MediaQuery.textScalerOf(context).scale(1) > 1.3)
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [confirm, decline])
            else
              Row(spacing: 8, children: [SizedBox(width: 120, child: decline), Expanded(child: confirm)]),
          ]),
        ),
      ),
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
            child: Column(spacing: 2, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: ZV31Text.section.copyWith(color: warn ? z.warningFg : z.ink)),
              ),
              Text(label, textAlign: TextAlign.center, style: ZV31Text.micro.copyWith(color: z.inkMuted)),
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
        for (var i = 0; i < figures.length; i++) Expanded(child: cell(i)),
      ]),
    );
  }
}
