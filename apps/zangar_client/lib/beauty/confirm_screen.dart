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

  /// The code field is shown once the client taps the «Промокод» row.
  bool _promoOpen = false;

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
      openAppointment(navigator, store, created.visit.id);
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
  Widget build(BuildContext context) => BeautyPage(
        bottom: _bar,
        builder: (context) => Column(children: [
          beautyAppBar(context, Strings.of(context)['beConfirmTitle'], Strings.of(context)['detailsBack']),
          Expanded(child: _body(context)),
        ]),
      );

  Widget _bar(BuildContext context) {
    final s = Strings.of(context);
    return BeautyDock(
      child: BeautyButton(
        key: const Key('booking-confirm'),
        label: s['beConfirm'],
        busy: _busy,
        onPressed: () => AuthGuard.require(context, reasonKey: 'authGuardOrder', action: _confirm),
      ),
    );
  }

  int get _due {
    final promo = _promo;
    return promo == null || promo.indicative ? widget.draft.price : promo.payable;
  }

  /// A label with its value at the other side; large text puts the value under the label.
  Widget _row(BuildContext context, String label, String value, {bool strong = false}) {
    final z = ZV31.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: MergeSemantics(
        child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
          Text(label, style: (strong ? ZV31Text.subtitle : ZV31Text.body).copyWith(color: strong ? z.ink : z.inkMuted)),
          Text(value, textAlign: TextAlign.end, style: (strong ? ZV31Text.title : ZV31Text.bodyStrong).copyWith(color: z.ink)),
        ]),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final s = Strings.of(context);
    final z = ZV31.of(context);
    final draft = widget.draft;
    final muted = ZV31Text.caption.copyWith(color: z.inkMuted);
    return ListView(key: const Key('booking-summary'), padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
      BeautyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _row(context, s['beWhere'], widget.salon.name),
          _row(context, s['beWhenLabel'], visitTimeText(s, draft.slot!.start)),
          _row(context, s['beMasterLabel'], draft.master?.name ?? s['beAnyMaster']),
          if (draft.services.length == 1)
            _row(context, s['beServicesLabel'], draft.services.single.title)
          else ...[
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(s['beServicesLabel'], style: ZV31Text.body.copyWith(color: z.inkMuted))),
            for (final o in draft.services)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(o.title, style: ZV31Text.bodyStrong.copyWith(color: z.ink))),
                const SizedBox(width: 12),
                Text(priceText(s, o.price, from: o.priceFrom), style: ZV31Text.body.copyWith(color: z.ink)),
              ]),
          ],
          _row(context, s['beCost'], priceText(s, _due, from: draft.priceFrom), strong: true),
        ]),
      ),
      const SizedBox(height: 8),
      Text(s['beContactShared'], key: const Key('booking-contact-note'), style: muted),
      if (draft.priceFrom) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s['beFromNote'], key: const Key('booking-from-note'), style: muted)),
      const SizedBox(height: 12),
      BeautyNote(text: s['bePayNote']),
      if (_promoEnabled && !_promoOpen) ...[
        const SizedBox(height: 12),
        ZV31ListRow(key: const Key('promo-row'), icon: ZV31Glyph.pencil, title: s['bePromo'], subtitle: s['bePromoEnter'], onTap: () => setState(() => _promoOpen = true)),
      ],
      if (_promoEnabled && _promoOpen) ...[
        const SizedBox(height: 12),
        PromoBox(
          code: _promo?.code,
          discount: _promo?.discount ?? 0,
          payable: _promo?.payable ?? draft.price,
          note: (_promo?.indicative ?? false) ? s['bePromoFromPrice'] : null,
          onApply: _quote,
          onRemove: () async => setState(() => _promo = null),
          margin: EdgeInsets.zero,
        ),
      ],
      if (_error != null)
        Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, key: const Key('booking-error'), style: ZV31Text.bodyStrong.copyWith(color: z.dangerFg))),
    ]);
  }
}
