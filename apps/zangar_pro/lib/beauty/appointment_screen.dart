import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../ui/strings.dart' show formatDayLong;
import 'kit.dart';
import 'strings.dart';
import 'v2.dart';
import 'workspaces.dart';

typedef _Detail = ({Appointment visit, ProClient? client, String salon, String? address});

/// One visit with the specialist's actions of the server: accept, decline, start, complete. There is no
/// cancellation by the specialist and no client name in the API, so neither is shown.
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
    if (action == 'decline' && !await _confirm(context, 'declineTitle', 'declineBody', 'declineVisit', danger: true)) {
      return;
    }
    if (!context.mounted) return;
    if (action == 'complete' && !await _confirm(context, 'completeTitle', 'completeBody', 'completeVisit')) return;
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

  Future<bool> _confirm(BuildContext context, String title, String body, String action, {bool danger = false}) async {
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(s[title]),
            content: Text(s[body]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s['keep'])),
              FilledButton(
                key: const Key('beauty-confirm'),
                style: danger ? FilledButton.styleFrom(backgroundColor: z.danger, foregroundColor: z.onDanger) : null,
                onPressed: () => Navigator.pop(context, true),
                child: Text(s[action]),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) => BeautyTheme(
    child: Scaffold(
      body: BeautyLoad<_Detail>(
        load: _load,
        changes: _changes,
        header: const V2BackHeader(''),
        builder: (context, data, reload) => Column(
          children: [
            V2BackHeader('#${data.visit.number}'),
            Expanded(child: _Content(data: data)),
            _Actions(visit: data.visit, busy: _busy, onAct: (v, a) => _act(context, v, a, reload)),
          ],
        ),
      ),
    ),
  );
}

class _Content extends StatelessWidget {
  const _Content({required this.data});
  final _Detail data;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    final v = data.visit;
    final step = const ['assigned', 'accepted', 'in_progress', 'completed'].indexOf(v.status);
    return BeautyList(
      children: [
        _Summary(data: data),
        if (step >= 0) ...[V2Section(s['progress']), _Stepper(current: step)],
        V2Section(s['inSalon']),
        V2Item(icon: Icons.storefront_outlined, title: data.salon, subtitle: data.address),
        for (final item in _items(v)) _item(s, z, item),
        const SizedBox(height: 4),
        if (v.status == 'assigned' || v.status == 'accepted') V2Note(s['declineHint']),
        if (Appointment.closed.contains(v.status)) V2Note(s['closed_${v.status}']),
      ],
    );
  }

  /// The visit's services; an older answer without them still names the booked service.
  static List<VisitItem> _items(Appointment v) =>
      v.items.isNotEmpty ? v.items : [VisitItem(v.serviceId, v.title, v.priceFrom, v.price, v.minutes, 0)];

  Widget _item(BeautyStrings s, ZangarColors z, VisitItem i) => V2Item(
    icon: Icons.content_cut,
    title: i.title,
    subtitle: [
      '${i.minutes} ${s['minutes']}',
      if (i.buffer > 0) '${i.buffer} ${s['minutes']} ${s['buffer']}',
    ].join(' + '),
    trailing: Text(
      price(s, i.priceFrom, i.price),
      style: TextStyle(fontWeight: FontWeight.w800, color: z.ink),
    ),
  );
}

/// Status and time, the service, the price and, when the server names them, the client.
class _Summary extends StatelessWidget {
  const _Summary({required this.data});
  final _Detail data;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final z = ZangarColors.of(context);
    final v = data.visit;
    final muted = TextStyle(fontSize: 12, color: z.muted);
    final line = Divider(height: 20, color: z.outline);
    return V2Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              V2Chip(v.status == 'assigned' ? s['waitingYou'] : s.status(v.status), visitColors(context, v.status)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${formatDayLong(s.lang, v.start)} · ${clock(v.start)}–${clock(v.end)}',
                  textAlign: TextAlign.right,
                  style: muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            v.fullTitle,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: z.ink),
          ),
          Text('${s['beautyLabel']} · ${v.minutes} ${s['minutes']}', style: muted),
          line,
          Row(
            children: [
              Expanded(child: Text(s['cost'], style: muted)),
              Text(
                price(s, v.priceFrom, v.payable),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: z.ink),
              ),
            ],
          ),
          if (v.discount > 0) ...[
            const SizedBox(height: 4),
            Text(
              s['promoDiscount'].replaceAll('{d}', price(s, false, v.discount)).replaceAll('{c}', v.promoCode ?? ''),
              key: const Key('visit-discount'),
              style: muted,
            ),
          ],
          if (data.client != null) ...[line, _client(s, z, data.client!)],
        ],
      ),
    );
  }

  Widget _client(BeautyStrings s, ZangarColors z, ProClient client) => Row(
    key: const Key('client'),
    children: [
      V2Avatar(client.name ?? s['client']),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              client.name ?? s['client'],
              style: TextStyle(fontWeight: FontWeight.w700, color: z.ink),
            ),
            Text([s['client'], ?client.phoneMasked].join(' · '), style: TextStyle(fontSize: 12, color: z.muted)),
            if (client.typedBySalon) Text(s['contactTyped'], style: TextStyle(fontSize: 11.5, color: z.muted)),
            if (client.salonEntry) Text(s['salonEntry'], style: TextStyle(fontSize: 11.5, color: z.muted)),
          ],
        ),
      ),
    ],
  );
}

/// The vertical «Ход работы» of the reference with the four states the server has.
class _Stepper extends StatelessWidget {
  const _Stepper({required this.current});
  final int current;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final labels = [s['stepNew'], s['stepConfirmed'], s['stepWork'], s['stepFinished']];
    return V2Card(child: Column(children: [for (final (i, label) in labels.indexed) _row(context, s, i, label)]));
  }

  Widget _row(BuildContext context, BeautyStrings s, int i, String label) {
    final z = ZangarColors.of(context);
    // A completed visit has every step done, including the last.
    final done = i < current || current == 3;
    final now = i == current && !done;
    final state = done ? s['stateDone'] : s[now ? 'stateCurrent' : 'stateWaiting'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: done ? z.success.bg : (now ? z.primary : z.primaryContainer),
            child: done
                ? Icon(Icons.check, size: 13, color: z.success.fg)
                : Text(
                    '${i + 1}',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: 11, color: now ? z.onPrimary : z.muted),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: z.ink),
                ),
                Text(state, style: TextStyle(fontSize: 12, color: z.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.visit, required this.busy, required this.onAct});
  final Appointment visit;
  final bool busy;
  final Future<void> Function(Appointment, String) onAct;

  @override
  Widget build(BuildContext context) {
    final s = BeautyStrings.of(context);
    final primary = switch (visit.status) {
      'assigned' => ('accept', s['acceptVisit']),
      'accepted' => ('start', s['startVisit']),
      'in_progress' => ('complete', s['completeVisit']),
      _ => null,
    };
    if (primary == null) return const SizedBox.shrink();
    final (action, label) = primary;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(17, 8, 17, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            V2Button(key: Key('act-$action'), label: label, onPressed: busy ? null : () => onAct(visit, action)),
            if (visit.status == 'assigned' || visit.status == 'accepted') ...[
              const SizedBox(height: 8),
              V2Button(
                key: const Key('act-decline'),
                label: s['declineVisit'],
                soft: true,
                danger: true,
                onPressed: busy ? null : () => onAct(visit, 'decline'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
