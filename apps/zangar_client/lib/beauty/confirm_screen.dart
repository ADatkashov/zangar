import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../ui/route_guard.dart';
import '../ui/strings.dart';
import 'appointment_screen.dart' show openAppointment;
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';
import 'booking_draft.dart';
import 'promo_box.dart';

/// «Подтверждение записи»: the whole visit before it is sent. Pops a message key when the time was lost.
class ConfirmScreen extends StatefulWidget {
  const ConfirmScreen({super.key, required this.store, required this.salon, required this.draft});
  final BeautyStore store;
  final SalonCard salon;
  final BookingDraft draft;

  @override
  State<ConfirmScreen> createState() => _ConfirmScreenState();
}

class _ConfirmScreenState extends State<ConfirmScreen> {
  /// One key per confirmation screen: pressing again after a lost answer cannot book twice.
  final String _key = List.generate(32, (_) => Random.secure().nextInt(16).toRadixString(16)).join();
  bool _busy = false;
  String? _error;
  bool _promoEnabled = false;

  /// The accepted preview of a typed code; applied right after the booking is created.
  PromoQuote? _promo;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPromo());
  }

  Future<void> _loadPromo() async {
    final enabled = await widget.store.api.promoEnabled();
    if (mounted && enabled) setState(() => _promoEnabled = true);
  }

  Future<void> _quote(String code) async {
    final quote = await widget.store.api.quotePromo(code, widget.draft.ids);
    if (mounted) setState(() => _promo = quote);
  }

  static const _lostTime = {'slot_taken': 'beSlotTaken', 'invalid_slot': 'beInvalidSlot', 'specialist_not_available': 'beMasterBusy'};

  Future<void> _confirm() async {
    final s = Strings.of(context);
    final draft = widget.draft;
    final messenger = ScaffoldMessenger.of(context);
    final route = ModalRoute.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final store = widget.store;
      final created = await store.api.book(_key, serviceIds: draft.ids, specialistId: draft.master?.id, slotStart: draft.slot!.wire);
      final promoRefused = await _applyPromo(store, created.visit.id);
      await store.loadAppointments();
      final refused = promoRefused == null ? null : s['bePromoNotApplied'].replaceAll('{e}', errorText(s, promoRefused));
      // Back was pressed, or another screen was opened over this one, while booking: the visit exists, so say so.
      if (!mounted || !(route?.isCurrent ?? false)) {
        messenger.showSnackBar(SnackBar(content: Text(refused ?? s['beCreated'])));
        closeRoute(navigator, route);
        return;
      }
      if (refused != null) messenger.showSnackBar(SnackBar(content: Text(refused)));
      navigator.pop();
      openAppointment(navigator, store, created.visit.id, created: true);
    } on BeautyException catch (e) {
      if (!mounted) return;
      final lost = _lostTime[e.code];
      if (lost != null && (route?.isCurrent ?? false)) {
        navigator.pop(lost);
        return;
      }
      setState(() {
        _busy = false;
        _error = errorText(s, e);
      });
    }
  }

  /// The booking stands even when the code is refused; the refusal is returned to be shown.
  Future<BeautyException?> _applyPromo(BeautyStore store, String appointmentId) async {
    final promo = _promo;
    if (promo == null || promo.indicative) return null;
    try {
      await store.api.applyPromo(appointmentId, promo.code);
      return null;
    } on BeautyException catch (e) {
      return e;
    }
  }

  @override
  Widget build(BuildContext context) => BeautyPage(bottom: _bar, builder: _body);

  Widget _bar(BuildContext context) {
    final s = Strings.of(context);
    final c = ZHomeColors.of(context);
    final u = context.hpx;
    final draft = widget.draft;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(u(37), u(14), u(37), u(14)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text(s['beAfterVisit'], style: zHomeText(size: u(28), color: c.hint))),
            Text(priceText(s, _due, from: draft.priceFrom), style: zHomeText(size: u(40), weight: FontWeight.w800, color: c.price)),
          ]),
          SizedBox(height: u(14)),
          BeautyButton(
            key: const Key('booking-confirm'),
            label: s['beConfirm'],
            busy: _busy,
            onPressed: () => AuthGuard.require(context, reasonKey: 'authGuardOrder', action: _confirm),
          ),
        ]),
      ),
    );
  }

  int get _due {
    final promo = _promo;
    return promo == null || promo.indicative ? widget.draft.price : promo.payable;
  }

  Widget _block(BuildContext context, String label, List<Widget> children) {
    final u = context.hpx;
    return Padding(
      padding: EdgeInsets.fromLTRB(u(37), 0, u(37), u(18)),
      child: BeautyCard(
        child: SizedBox(
          width: double.infinity,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: zHomeText(size: u(24), weight: FontWeight.w700, color: ZHomeColors.of(context).hint)),
            SizedBox(height: u(8)),
            ...children,
          ]),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    final draft = widget.draft;
    final strong = zHomeText(size: u(32), weight: FontWeight.w800, color: c.ink, height: 1.3);
    final plain = zHomeText(size: u(28), color: c.ink, height: 1.4);
    return ListView(key: const Key('booking-summary'), children: [
      ZCheckoutHeader(title: s['beConfirmTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop(), centerTitle: true),
      SizedBox(height: u(16)),
      _block(context, s['beServicesLabel'], [
        for (final o in draft.services)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text('${o.title} · ${minutesText(s, o.minutes)}', style: plain)),
            SizedBox(width: u(12)),
            Text(priceText(s, o.price, from: o.priceFrom), style: plain),
          ]),
      ]),
      _block(context, s['beWhenLabel'], [Text(visitTimeText(s, draft.slot!.start), style: strong), Text(minutesText(s, draft.minutes), style: plain)]),
      _block(context, s['beWhere'], [Text(widget.salon.name, style: strong), if (widget.salon.address != null) Text(widget.salon.address!, style: plain)]),
      _block(context, s['beMasterLabel'], [Text(draft.master?.name ?? s['beAnyMaster'], style: strong)]),
      if (_promoEnabled)
        PromoBox(
          code: _promo?.code,
          discount: _promo?.discount ?? 0,
          payable: _promo?.payable ?? draft.price,
          note: (_promo?.indicative ?? false) ? s['bePromoFromPrice'] : null,
          onApply: _quote,
          onRemove: () async => setState(() => _promo = null),
        ),
      if (draft.priceFrom)
        Padding(padding: EdgeInsets.fromLTRB(u(37), 0, u(37), u(12)), child: Text(s['beFromNote'], key: const Key('booking-from-note'), style: zHomeText(size: u(26), color: c.hint, height: 1.3))),
      Padding(padding: EdgeInsets.symmetric(horizontal: u(37)), child: Text(s['bePayNote'], style: zHomeText(size: u(26), color: c.hint))),
      SizedBox(height: u(12)),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: u(37)),
        child: Text(s['beContactShared'], key: const Key('booking-contact-note'), style: zHomeText(size: u(26), color: c.hint, height: 1.3)),
      ),
      if (_error != null)
        Padding(padding: EdgeInsets.all(u(37)), child: Text(_error!, key: const Key('booking-error'), style: zHomeText(size: u(30), weight: FontWeight.w700, color: c.badge))),
    ]);
  }
}
