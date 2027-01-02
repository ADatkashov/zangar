import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'own_review.dart';
import 'reschedule_screen.dart';
import 'review_screen.dart';

/// Only the transitions the server allows from the current status.
class AppointmentActions extends StatefulWidget {
  const AppointmentActions({super.key, required this.store, required this.item, required this.onChanged, required this.builder});

  /// Lays the screen out: [notes] belong to the scrolling body, [buttons] to the dock.
  final Widget Function(BuildContext context, List<Widget> notes, List<Widget> buttons) builder;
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
        padding: const EdgeInsets.only(top: 12),
        child: Text(text, style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)),
      );

  Widget _button(String key, String label, VoidCallback? onPressed, {bool outlined = false}) {
    final text = Text(label, textAlign: TextAlign.center);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: outlined ? OutlinedButton(key: Key(key), onPressed: onPressed, child: text) : TextButton(key: Key(key), onPressed: onPressed, child: text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final item = widget.item;
    final a = item.visit;
    final done = a.status == 'completed';
    final policy = _changeable ? _policy : null;
    final reschedulable = _changeable && (policy?.reschedulable ?? true);
    final cancellable = _changeable && (policy?.cancellable ?? true);
    final until = policy?.until;
    final buttons = <Widget>[
      if (reschedulable) _button('appointment-reschedule', s['beReschedule'], _busy ? null : () => _push(RescheduleScreen(store: widget.store, item: item)), outlined: true),
      if (cancellable) _button('appointment-cancel', s['beCancel'], _busy ? null : _cancel),
      if (done && !item.completionConfirmed)
        _button('appointment-complete', s['beCompletion'], _busy ? null : () => _run(() => widget.store.api.confirmCompletion(a.id)), outlined: true),
      if (done && !a.reviewed) _button('appointment-review', s['beRate'], () => _push(BeautyReviewScreen(store: widget.store, item: item))),
    ];
    final notes = <Widget>[
      if (until != null && (cancellable || reschedulable)) _line(context, s['beChangeUntil'].replaceAll('{t}', visitTimeText(s, until))),
      if (_changeable && !cancellable && !reschedulable) _line(context, s['beWindowClosed']),
      if (done && item.completionConfirmed) Padding(padding: const EdgeInsets.only(top: 12), child: Text(s['beCompletionDone'], style: ZV31Text.caption.copyWith(color: z.inkMuted))),
      if (done && a.reviewed) Padding(padding: const EdgeInsets.only(top: 12), child: OwnReview(store: widget.store, id: a.id)),
    ];
    return widget.builder(context, notes, buttons);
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

  /// V3.1 127:105008. The frame has no reason field; the optional one stays, as the salon reads it.
  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    const size = Size(48, 48);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          Semantics(header: true, child: Text(s['beCancelTitle'], style: ZV31Text.title.copyWith(color: z.ink))),
          Text(s['beCancelBody'], style: ZV31Text.body.copyWith(color: z.inkMuted)),
          TextField(key: const Key('cancel-reason'), controller: _reason, maxLength: 300, decoration: InputDecoration(labelText: s['beCancelReason'])),
          FilledButton(
            key: const Key('cancel-yes'),
            onPressed: () => Navigator.of(context).pop(_reason.text.trim()),
            style: FilledButton.styleFrom(minimumSize: size, backgroundColor: z.dangerBg, foregroundColor: z.dangerFg),
            child: Text(s['beCancelYes'], textAlign: TextAlign.center),
          ),
          TextButton(key: const Key('cancel-keep'), onPressed: () => Navigator.of(context).pop(), child: Text(s['beKeep'], textAlign: TextAlign.center)),
        ]),
      ),
    );
  }
}
