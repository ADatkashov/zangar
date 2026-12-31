import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';
import 'own_review.dart';
import 'reschedule_screen.dart';
import 'review_screen.dart';

/// Only the transitions the server allows from the current status.
class AppointmentActions extends StatefulWidget {
  const AppointmentActions({super.key, required this.store, required this.item, required this.onChanged});
  final BeautyStore store;
  final ClientAppointment item;
  final Future<void> Function() onChanged;

  /// Statuses in which the client may move or cancel the visit.
  static const changeable = {'pending', 'confirmed', 'assigned', 'accepted'};

  @override
  State<AppointmentActions> createState() => _AppointmentActionsState();
}

class _AppointmentActionsState extends State<AppointmentActions> {
  bool _busy = false;
  CancellationPolicy? _policy;

  bool get _changeable => AppointmentActions.changeable.contains(widget.item.visit.status);

  @override
  void initState() {
    super.initState();
    unawaited(_loadPolicy());
  }

  @override
  void didUpdateWidget(AppointmentActions old) {
    super.didUpdateWidget(old);
    if (old.item.visit.version != widget.item.visit.version) unawaited(_loadPolicy());
  }

  Future<void> _loadPolicy() async {
    if (!_changeable) return;
    try {
      final policy = await widget.store.api.cancellationPolicy(widget.item.visit.id);
      if (mounted) setState(() => _policy = policy);
    } on BeautyException {
      // The buttons then follow the status; the server still refuses what is too late.
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    final s = Strings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on BeautyException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(s, e))));
    }
    await widget.onChanged();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _cancel() async {
    final reason = await showDialog<String>(context: context, builder: (_) => const _CancelDialog());
    if (reason == null || !mounted) return;
    final a = widget.item.visit;
    await _run(() => widget.store.api.cancel(a.id, reason: reason.isEmpty ? null : reason, expectedVersion: a.version));
  }

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await widget.onChanged();
  }

  Widget _line(BuildContext context, String text) => Padding(
        key: const Key('appointment-policy'),
        padding: EdgeInsets.only(bottom: context.hpx(16)),
        child: Text(text, textAlign: TextAlign.center, style: zHomeText(size: context.hpx(26), color: ZHomeColors.of(context).hint, height: 1.3)),
      );

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final item = widget.item;
    final a = item.visit;
    final done = a.status == 'completed';
    final policy = _changeable ? _policy : null;
    final reschedulable = _changeable && (policy?.reschedulable ?? true);
    final cancellable = _changeable && (policy?.cancellable ?? true);
    final until = policy?.until;
    final buttons = <Widget>[
      if (reschedulable) BeautyButton(key: const Key('appointment-reschedule'), label: s['beReschedule'], busy: _busy, onPressed: () => _push(RescheduleScreen(store: widget.store, item: item))),
      if (cancellable) BeautyButton(key: const Key('appointment-cancel'), label: s['beCancel'], secondary: true, busy: _busy, onPressed: _cancel),
      if (done && !item.completionConfirmed)
        BeautyButton(key: const Key('appointment-complete'), label: s['beCompletion'], busy: _busy, onPressed: () => _run(() => widget.store.api.confirmCompletion(a.id))),
      if (done && !a.reviewed) BeautyButton(key: const Key('appointment-review'), label: s['beRate'], secondary: true, onPressed: () => _push(BeautyReviewScreen(store: widget.store, item: item))),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), u(8), u(37), 0),
      child: Column(children: [
        if (until != null && (cancellable || reschedulable))
          _line(context, s['beChangeUntil'].replaceAll('{t}', visitTimeText(s, until))),
        if (_changeable && !cancellable && !reschedulable) _line(context, s['beWindowClosed']),
        for (final b in buttons) Padding(padding: EdgeInsets.only(bottom: u(16)), child: b),
        if (done && item.completionConfirmed) Text(s['beCompletionDone'], style: zHomeText(size: u(26), color: c.hint)),
        if (done && a.reviewed) OwnReview(store: widget.store, id: a.id),
      ]),
    );
  }
}

/// Pops the (possibly empty) reason, or null when the client keeps the booking.
class _CancelDialog extends StatefulWidget {
  const _CancelDialog();

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AlertDialog(
      title: Text(s['beCancelTitle']),
      content: TextField(key: const Key('cancel-reason'), controller: _reason, maxLength: 300, decoration: InputDecoration(labelText: s['beCancelReason'])),
      actions: [
        TextButton(key: const Key('cancel-keep'), onPressed: () => Navigator.of(context).pop(), child: Text(s['beKeep'])),
        TextButton(key: const Key('cancel-yes'), onPressed: () => Navigator.of(context).pop(_reason.text.trim()), child: Text(s['beCancelYes'])),
      ],
    );
  }
}
