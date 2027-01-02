import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'booking_payment.dart';
import 'final_price.dart';
import 'master_sheet.dart';
import 'reschedule_screen.dart';

/// Another specialist for an assigned visit. The server assigns only a confirmed one, so a later change goes with a new
/// time.
Future<void> changeMaster(BuildContext context, BeautyApi api, Appointment visit, VoidCallback changed) async {
  final id = await showMasterSheet(context, api, visit);
  if (id == null || id == visit.specialistId || !context.mounted) return;
  final moved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => RescheduleScreen(api: api, visit: visit, specialistId: id)));
  if (moved ?? false) changed();
}

/// The bottom zone: only the actions the server accepts in the booking's status, as the salon frames draw them.
class BookingActions extends StatefulWidget {
  const BookingActions(
      {super.key, required this.api, required this.visit, required this.changed, this.payment, this.finalPrices = false});
  final BeautyApi api;
  final Appointment visit;
  final VoidCallback changed;

  /// The payment of a completed visit.
  final Payment? payment;

  /// False when the server does not send the final-amount fields.
  final bool finalPrices;

  @override
  State<BookingActions> createState() => _BookingActionsState();
}

class _BookingActionsState extends State<BookingActions> {
  bool _busy = false;

  Future<void> _run(Future<Object?> Function() action) async {
    setState(() => _busy = true);
    await beautyRun(context, action);
    if (!mounted) return;
    setState(() => _busy = false);
    widget.changed();
  }

  Future<void> _ask(String title, String action, String endpoint, {String? body, bool danger = true}) async {
    final s = BeautyStrings.of(context);
    final keep = switch (endpoint) { 'decline' => s['keepDecline'], 'cancel' => s['keepCancel'], _ => s['cancel'] };
    if (await beautyConfirm(context,
        title: title, body: body ?? s['irreversible'], action: action, keep: keep, danger: danger)) {
      await _run(() => widget.api.act(widget.visit, endpoint));
    }
  }

  Future<void> _pickMaster(Future<Appointment> Function(String id) apply) async {
    final id = await showMasterSheet(context, widget.api, widget.visit);
    if (id != null) await _run(() => apply(id));
  }

  Future<void> _reschedule() async {
    final moved = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(builder: (_) => RescheduleScreen(api: widget.api, visit: widget.visit)));
    if (moved ?? false) widget.changed();
  }

  void _noShow() {
    final s = BeautyStrings.of(context);
    // The frame draws the button before the start too; then it only says when it applies.
    if (CityTime.now().isBefore(widget.visit.start)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['noShowLater'])));
      return;
    }
    _ask(s['noShowAsk'], s['noShowMark'], 'no-show', body: s['noShowLater'], danger: false);
  }

  Future<void> _finalPrice() async {
    await editFinalPrice(context, widget.api, widget.visit);
    widget.changed();
  }

  /// The server refuses any other amount than the payment's own, so there is nothing to type.
  Future<void> _received() => _run(() => widget.api.confirmPayment(widget.visit.id, widget.payment!.amount));

  Future<void> _notReceived() async {
    final reason = await askWhyNotReceived(context);
    if (reason != null) await _run(() => widget.api.rejectPayment(widget.visit.id, reason));
  }

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final api = widget.api;
    final z = ZV31.of(context);
    final v = widget.visit;
    final status = v.status;
    final live = const {'confirmed', 'assigned', 'accepted'}.contains(status);
    final masterLabel = s[v.specialistId == null ? 'pickMaster' : 'changeMaster'];
    // Without a method the salon would have to state one; the client picks it first.
    final payment = widget.payment;
    final unpaid = payment != null && payment.status != 'succeeded' && payment.method != null;

    VoidCallback? on(VoidCallback f) => _busy ? null : f;
    Widget primary(Key key, String label, VoidCallback f) => FilledButton(
        key: key,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        onPressed: on(f),
        child: Text(label, textAlign: TextAlign.center));
    Widget outlined(String key, String label, VoidCallback f) => OutlinedButton(
        key: Key('act-$key'),
        style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: z.ink,
            side: BorderSide(color: z.controlBorder),
            padding: const EdgeInsets.symmetric(horizontal: 8)),
        onPressed: on(f),
        child: Text(label, textAlign: TextAlign.center));
    Widget quiet(Key key, String label, VoidCallback f) => TextButton(
        key: key,
        style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: on(f),
        child: Text(label, textAlign: TextAlign.center));
    Widget pair(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]);

    final rows = <Widget>[
      if (status == 'pending') ...[
        primary(const Key('act-confirm'), s['confirm'], () => _run(() => api.confirm(v))),
        pair(outlined('master', masterLabel, () => _pickMaster((id) => api.confirm(v, specialistId: id))),
            quiet(const Key('act-decline'), s['decline'], () => _ask(s['declineAsk'], s['decline'], 'decline'))),
      ],
      if (status == 'confirmed')
        primary(const Key('act-master'), masterLabel, () => _pickMaster((id) => api.assign(v, id))),
      if (status == 'assigned' || status == 'accepted')
        primary(const Key('act-start'), s['start'], () => _run(() => api.act(v, 'start'))),
      if (status == 'in_progress') ...[
        primary(const Key('act-complete'), s['completeFor'].replaceAll('{amount}', money(v.payable)),
            () => _run(() => api.act(v, 'complete'))),
        if (widget.finalPrices && finalPriceOpen(v))
          quiet(const Key('final-price-edit'), s[v.finalPrice == null ? 'fpSet' : 'fpChange'], _finalPrice),
      ],
      if (live) ...[
        pair(outlined('reschedule', s['reschedule'], _reschedule), outlined('no-show', s['noShow'], _noShow)),
        quiet(const Key('act-cancel'), s['cancelBooking'], () => _ask(s['cancelAsk'], s['cancelBooking'], 'cancel')),
      ],
      if (unpaid) ...[
        primary(const Key('payment-confirm'), s['received'], _received),
        if (payment.status == 'processing') quiet(const Key('payment-reject'), s['notReceived'], _notReceived),
      ],
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: rows),
    );
  }
}
