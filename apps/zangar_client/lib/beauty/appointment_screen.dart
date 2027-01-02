import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../account/account_widgets.dart';
import '../ui/route_guard.dart';
import '../ui/strings.dart';
import 'appointment_actions.dart';
import 'appointment_facts.dart';
import 'appointment_feed.dart';
import 'appointment_promo.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';
import 'final_price.dart';
import 'payment_section.dart';

/// Opens one visit, never stacking the same screen twice (a push tapped again).
void openAppointment(NavigatorState navigator, BeautyStore store, String id) {
  pushOnce(navigator, 'beauty-appointment-$id', (_) => AppointmentScreen(store: store, id: id));
}

/// One salon visit: where it stands, what was booked and what the client may do now.
class AppointmentScreen extends StatefulWidget {
  const AppointmentScreen({super.key, required this.store, required this.id});

  /// How often an open visit asks the server whether it changed.
  static const pollInterval = Duration(seconds: 20);

  final BeautyStore store;
  final String id;

  @override
  State<AppointmentScreen> createState() => _AppointmentScreenState();
}

class _AppointmentScreenState extends State<AppointmentScreen> {
  ClientAppointment? _item;
  BeautyException? _error;
  String _lang = '';
  int _version = 0;
  bool _loading = false;
  late final _feed = AppointmentFeed(widget.store.api);
  Timer? _poll;
  bool _polling = false;
  /// The feed announced a change that has not been read yet.
  bool _stale = false;

  /// The declined amount the client has moved on from with «К визиту».
  int? _seenDeclined;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_onStore);
    unawaited(_feed.changed(widget.id));
    _poll = Timer.periodic(AppointmentScreen.pollInterval, (_) => unawaited(_check()));
  }

  /// Only the visit on top, in a foreground app, asks.
  Future<void> _check() async {
    final state = WidgetsBinding.instance.lifecycleState;
    if (_polling || _loading || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    if (state != null && state != AppLifecycleState.resumed) return;
    _polling = true;
    final changed = await _feed.changed(widget.id);
    _polling = false;
    _stale = _stale || changed;
    if (_stale && mounted) await _changed();
  }

  @override
  void dispose() {
    _poll?.cancel();
    widget.store.removeListener(_onStore);
    super.dispose();
  }

  /// A push or a resumed app re-reads the visits; a visit that moved on is read again here.
  void _onStore() {
    final shown = _item?.visit;
    if (shown == null || _loading) return;
    for (final a in widget.store.appointments) {
      if (a.visit.id != widget.id) continue;
      final v = a.visit;
      final answered = v.finalPrice != shown.finalPrice || v.finalPriceStatus != shown.finalPriceStatus;
      if (v.version > shown.version || (v.version == shown.version && answered)) unawaited(_load());
      return;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Strings.of(context).lang;
    if (lang == _lang) return;
    _lang = lang;
    unawaited(_load());
  }

  /// Also refreshes the list of the orders tab, so both never disagree.
  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _error = null);
    _loading = true;
    try {
      final item = await widget.store.api.appointment(widget.id, _lang);
      if (!mounted) return;
      setState(() {
        _item = item;
        _stale = false;
        _version++;
      });
    } on BeautyException catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      _loading = false;
    }
  }

  Future<void> _changed() async {
    final store = widget.store;
    await _load();
    await store.loadAppointments();
  }

  @override
  Widget build(BuildContext context) => AccountTheme(
        builder: (context) => Scaffold(
          body: LayoutBuilder(
            builder: (context, box) => ZHomeScale(
              unit: ZHomeScale.unitFor(box.maxWidth),
              child: SafeArea(bottom: false, child: Builder(builder: _page)),
            ),
          ),
        ),
      );

  Widget _page(BuildContext context) {
    final s = Strings.of(context);
    final item = _item;
    final error = _error;
    final header = ZV31AppBar.back(
      title: item == null ? s['beStUnknown'] : s['beBooking'].replaceAll('{n}', item.visit.number),
      backLabel: s['detailsBack'],
      onBack: () => Navigator.of(context).maybePop(),
    );
    if (item == null) {
      return Column(children: [
        header,
        Expanded(
          child: error == null
              ? const Center(key: Key('appointment-loading'), child: CircularProgressIndicator())
              : ListView(children: [
                  BeautyMessage(key: const Key('appointment-error'), icon: Icons.cloud_off_rounded, title: error.offline ? errorText(s, error) : s['beLoadFailed'], action: s['retry'], onAction: _load),
                ]),
        ),
      ]);
    }
    final visit = item.visit;
    return AppointmentActions(
      store: widget.store,
      item: item,
      onChanged: _changed,
      builder: (context, notes, buttons) => PaymentSection(
        version: _version,
        store: widget.store,
        item: item,
        onChanged: _changed,
        builder: (context, paid, notice, payment, claim) {
          final answering = visit.finalPriceWaiting;
          // A declined amount is said first; the visit with its payment follows «К визиту».
          final declined = !answering && FinalPriceNotice.shown(visit) && visit.finalPrice != _seenDeclined && !const {'processing', 'succeeded'}.contains(paid?.status);
          final proposal = answering || declined;
          final dock = answering
              ? <Widget>[FinalPriceAnswer(store: widget.store, visit: visit, onChanged: _changed)]
              : declined
                  ? <Widget>[
                      OutlinedButton(key: const Key('final-price-to-visit'), onPressed: () => setState(() => _seenDeclined = visit.finalPrice), child: Text(s['beFpToVisit'])),
                    ]
                  : <Widget>[?claim, ...buttons];
          final chat = const {'pending', 'confirmed', 'assigned', 'accepted'}.contains(visit.status) || (!proposal && paid?.status == 'disputed');
          return Column(children: [
            header,
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  key: const Key('appointment-page'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    if (proposal) FinalPriceNotice(visit: visit) else notice ?? _Headline(visit: visit, payment: paid),
                    const SizedBox(height: 10),
                    AppointmentFacts(item: item),
                    const SizedBox(height: 12),
                    AppointmentPromo(store: widget.store, item: item, onChanged: _changed),
                    if (proposal) Text(s['bePayHint'], style: ZV31Text.caption.copyWith(color: ZV31.of(context).inkMuted)) else payment,
                    if (chat) const _ChatUnavailable(),
                    if (!proposal) ...notes,
                  ],
                ),
              ),
            ),
            if (dock.isNotEmpty) _Dock(children: dock),
          ]);
        },
      ),
    );
  }
}

/// V3.1 127:104938: the salon chat does not exist yet; the row only says so.
class _ChatUnavailable extends StatelessWidget {
  const _ChatUnavailable();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: ZV31ListRow(key: const Key('appointment-chat-unavailable'), icon: ZV31Glyph.chat, title: Strings.of(context)['beChatUnavailable']),
      );
}

/// V3.1 headline card: the status, one sentence about it and the time of the visit.
class _Headline extends StatelessWidget {
  const _Headline({required this.visit, required this.payment});
  final Appointment visit;
  final Payment? payment;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final (tone, title) = switch (visit.status) {
      'pending' => (ZV31Tone.warning, 'beHeroPending'),
      'confirmed' || 'assigned' || 'accepted' => (ZV31Tone.success, 'beHeroConfirmed'),
      'in_progress' => (ZV31Tone.info, 'beHeroInProgress'),
      'completed' => (ZV31Tone.success, 'beHeroCompleted'),
      'cancelled' => (ZV31Tone.warning, 'beHeroCancelled'),
      'declined' => (ZV31Tone.danger, 'beHeroDeclined'),
      'no_show' => (ZV31Tone.danger, 'beHeroNoShow'),
      _ => (ZV31Tone.neutral, 'beStUnknown'),
    };
    // V3.1 127:104955, 1486:525177, 1486:525253: after the visit the card is about the payment.
    final (tag, heading, body) = switch (payment?.status) {
      'processing' => (ZV31StatusTag(s['bePayAwaitTag'], tone: ZV31Tone.warning, showIcon: false), 'bePayAwaitTitle', s['bePayAwaitBody']),
      'succeeded' => (ZV31StatusTag(s['bePaidTag'], tone: ZV31Tone.success, showIcon: false), 'bePaidTitle', s['bePaidBody']),
      final state => (
          ZV31StatusTag(statusLabelOf(s, visit.status), tone: tone, showIcon: false),
          title,
          visit.status == 'completed' && state != null ? s['bePayMarkBody'] : visitTimeText(s, visit.start),
        ),
    };
    return Card(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          tag,
          const SizedBox(height: 10),
          Semantics(header: true, child: Text(s[heading], style: ZV31Text.headline.copyWith(color: z.ink))),
          const SizedBox(height: 8),
          Text(body, style: ZV31Text.body.copyWith(color: z.inkMuted)),
        ]),
      ),
    );
  }
}

/// The V3.1 bottom zone that holds the actions of the screen.
class _Dock extends StatelessWidget {
  const _Dock({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final z = ZV31.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: z.surface, boxShadow: ZV31.dockShadow),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          // Large text may make the actions taller than a small screen allows.
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
            child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
          ),
        ),
      ),
    );
  }
}
