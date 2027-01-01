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
void openAppointment(NavigatorState navigator, BeautyStore store, String id, {bool created = false}) {
  pushOnce(navigator, 'beauty-appointment-$id', (_) => AppointmentScreen(store: store, id: id, created: created));
}

/// One salon visit: where it stands, what was booked and what the client may do now.
class AppointmentScreen extends StatefulWidget {
  const AppointmentScreen({super.key, required this.store, required this.id, this.created = false});

  /// How often an open visit asks the server whether it changed.
  static const pollInterval = Duration(seconds: 20);

  final BeautyStore store;
  final String id;
  final bool created;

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
        builder: (context, notice, payment, claim) {
          final answering = visit.finalPriceWaiting;
          // While an amount waits for an answer the dock is about it alone.
          final dock = answering ? <Widget>[FinalPriceAnswer(store: widget.store, visit: visit, onChanged: _changed)] : [?claim, ...buttons];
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
                    if (FinalPriceNotice.shown(visit)) FinalPriceNotice(visit: visit) else notice ?? _Headline(visit: visit, created: widget.created),
                    const SizedBox(height: 10),
                    AppointmentFacts(item: item),
                    const SizedBox(height: 12),
                    AppointmentPromo(store: widget.store, item: item, onChanged: _changed),
                    payment,
                    if (answering) ...[?claim, ...buttons],
                    ...notes,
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

/// V3.1 headline card: the status, one sentence about it and the time of the visit.
class _Headline extends StatelessWidget {
  const _Headline({required this.visit, required this.created});
  final Appointment visit;
  final bool created;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final (tone, title) = switch (visit.status) {
      'pending' => (ZV31Tone.warning, 'beHeroPending'),
      'confirmed' || 'assigned' || 'accepted' => (ZV31Tone.success, 'beHeroConfirmed'),
      'in_progress' => (ZV31Tone.info, 'beHeroInProgress'),
      'completed' => (ZV31Tone.success, 'beHeroCompleted'),
      'cancelled' => (ZV31Tone.danger, 'beHeroCancelled'),
      'declined' => (ZV31Tone.danger, 'beHeroDeclined'),
      'no_show' => (ZV31Tone.danger, 'beHeroNoShow'),
      _ => (ZV31Tone.neutral, 'beStUnknown'),
    };
    return Card(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ZV31StatusTag(statusLabelOf(s, visit.status), tone: tone, showIcon: false),
          const SizedBox(height: 10),
          Semantics(header: true, child: Text(s[title], style: ZV31Text.headline.copyWith(color: z.ink))),
          const SizedBox(height: 8),
          Text(visitTimeText(s, visit.start), style: ZV31Text.body.copyWith(color: z.inkMuted)),
          if (created) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s['beCreated'], key: const Key('appointment-created'), style: ZV31Text.bodyStrong.copyWith(color: z.ink))),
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
