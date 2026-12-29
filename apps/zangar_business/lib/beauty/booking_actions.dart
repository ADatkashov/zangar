import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import 'beauty_kit.dart';
import 'beauty_strings.dart';
import 'master_sheet.dart';
import 'reschedule_screen.dart';

/// Only the actions the server accepts in the booking's status.
class BookingActions extends StatefulWidget {
  const BookingActions({super.key, required this.api, required this.visit, required this.changed});
  final BeautyApi api;
  final Appointment visit;
  final VoidCallback changed;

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

  Future<void> _ask(String title, String action, String endpoint) async {
    final s = BeautyStrings.of(context);
    if (await beautyConfirm(context, title: title, body: s['irreversible'], action: action, keep: s['keep'])) {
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

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final api = widget.api;
    final z = ZangarColors.of(context);
    final v = widget.visit;
    final status = v.status;
    final live = const {'confirmed', 'assigned', 'accepted'}.contains(status);
    final started = !CityTime.now().isBefore(v.start);

    VoidCallback? on(VoidCallback f) => _busy ? null : f;
    Widget primary(String key, IconData icon, String label, VoidCallback f) =>
        FilledButton.icon(key: Key('act-$key'), onPressed: on(f), icon: Icon(icon), label: Text(label));
    Widget tonal(String key, String label, VoidCallback f) => FilledButton.tonal(
          key: Key('act-$key'),
          style: FilledButton.styleFrom(
              backgroundColor: z.primaryContainer, foregroundColor: z.onPrimaryContainer, padding: const EdgeInsets.symmetric(horizontal: 8)),
          onPressed: on(f),
          child: Text(label, textAlign: TextAlign.center),
        );
    Widget outlined(String key, String label, VoidCallback f, {bool danger = false}) => OutlinedButton(
          key: Key('act-$key'),
          style: danger
              ? OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error, side: BorderSide(color: Theme.of(context).colorScheme.error))
              : null,
          onPressed: on(f),
          child: Text(label),
        );
    Widget pair(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: ZSpace.sm), Expanded(child: b)]);

    final rows = <Widget>[
      if (status == 'pending') ...[
        primary('confirm', Icons.check, s['confirm'], () => _run(() => api.confirm(v))),
        pair(tonal('master', s['pickMaster'], () => _pickMaster((id) => api.confirm(v, specialistId: id))),
            outlined('decline', s['decline'], () => _ask(s['declineAsk'], s['decline'], 'decline'), danger: true)),
      ],
      if (status == 'confirmed')
        primary('master', Icons.person_add_alt, s['pickMaster'], () => _pickMaster((id) => api.assign(v, id))),
      if (status == 'assigned' || status == 'accepted')
        primary('start', Icons.play_arrow, s['start'], () => _run(() => api.act(v, 'start'))),
      if (status == 'in_progress') primary('complete', Icons.check, s['complete'], () => _run(() => api.act(v, 'complete'))),
      if (live) ...[
        tonal('reschedule', s['reschedule'], _reschedule),
        if (!started) BeautyNote(s['noShowLater']),
        if (started)
          pair(outlined('no-show', s['noShow'], () => _ask(s['noShowAsk'], s['noShow'], 'no-show')),
              outlined('cancel', s['cancelBooking'], () => _ask(s['cancelAsk'], s['cancelBooking'], 'cancel'), danger: true))
        else
          outlined('cancel', s['cancelBooking'], () => _ask(s['cancelAsk'], s['cancelBooking'], 'cancel'), danger: true),
      ],
      if (status == 'pending') tonal('reschedule', s['reschedule'], _reschedule),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final row in rows) Padding(padding: const EdgeInsets.only(bottom: ZSpace.sm), child: row),
    ]);
  }
}
