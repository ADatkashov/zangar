import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:zangar_beauty_api/zangar_beauty_api.dart';
import 'package:zangar_design/zangar_design.dart';

import '../auth/auth_guard.dart';
import '../service_details/share.dart';
import '../marketing/growth_api.dart';
import '../ui/strings.dart';
import 'beauty_store.dart';
import 'beauty_text.dart';
import 'beauty_ui.dart';
import 'booking_bar.dart';
import 'booking_draft.dart';
import 'confirm_screen.dart';
import 'salon_header.dart';
import 'salon_tabs.dart';
import 'slot_picker.dart';

/// A salon: gallery, facts, tabs and the booking choices with a sticky total.
class SalonScreen extends StatefulWidget {
  const SalonScreen({super.key, required this.store, required this.salonId});
  final BeautyStore store;
  final String salonId;

  @override
  State<SalonScreen> createState() => _SalonScreenState();
}

class _SalonScreenState extends State<SalonScreen> {
  SalonDetail? _detail;
  BeautyException? _error;
  PublicReviewPage? _reviews;
  bool _reviewsFailed = false;
  int _reviewPage = 0;
  SalonTab _tab = SalonTab.services;
  BookingDraft _draft = const BookingDraft();
  String _lang = '';

  /// Bumped to make the picker re-read the times after a taken slot.
  int _slotsVersion = 0;

  /// Masters who can take every chosen service, as the server says; null until it has.
  Set<String>? _able;
  int _ableSeq = 0;

  Future<void> _loadAble() async {
    final seq = ++_ableSeq;
    final ids = _draft.ids;
    Set<String>? able;
    if (ids.isNotEmpty) {
      try {
        able = await widget.store.api.bookableMasters(widget.salonId, ids);
      } on BeautyException {
        // All masters stay offered; the slots answer for the chosen one is still authoritative.
      }
    }
    if (!mounted || seq != _ableSeq) return;
    setState(() {
      _able = able;
      final chosen = _draft.master;
      if (able != null && chosen != null && !able.contains(chosen.id)) _draft = _draft.withMaster(null);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final lang = Strings.of(context).lang;
    if (lang == _lang) return;
    _lang = lang;
    unawaited(_load());
    if (AuthGuard.isSignedIn(context) && widget.store.favoriteSalons == null) unawaited(widget.store.loadFavorites());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final detail = await widget.store.api.salon(widget.salonId, _lang);
      if (mounted) setState(() => _detail = detail);
    } on BeautyException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  bool _reviewsLoading = false;

  Future<void> _loadReviews({int page = 0}) async {
    if (_reviewsLoading) return;
    _reviewsLoading = true;
    setState(() => _reviewsFailed = false);
    try {
      final next = await widget.store.api.reviews(widget.salonId, _lang, page: page);
      if (!mounted) return;
      final before = page == 0 ? const <PublicReview>[] : _reviews!.items;
      setState(() {
        _reviewPage = page;
        _reviews = PublicReviewPage(next.average, next.total, [...before, ...next.items], next.hasNext);
      });
    } on BeautyException {
      if (mounted) setState(() => _reviewsFailed = true);
    } finally {
      _reviewsLoading = false;
    }
  }

  void _select(SalonTab tab) {
    setState(() => _tab = tab);
    if (tab == SalonTab.reviews && _reviews == null) unawaited(_loadReviews());
  }

  void _toggle(SalonOffer offer) {
    if (!_draft.has(offer) && _draft.services.length >= BookingDraft.maxServices) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)['beMaxServices'])));
      return;
    }
    setState(() => _draft = _draft.toggle(offer));
    unawaited(_loadAble());
  }

  void _favorite() {
    final s = Strings.of(context);
    final salon = _detail!.salon;
    AuthGuard.require(context, reasonKey: 'authGuardFavorite', action: () async {
      final ok = await widget.store.setFavorite(salon, !widget.store.isFavorite(salon.id));
      if (!ok && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s['beActionFailed'])));
    });
  }

  void _share(BuildContext origin) {
    final salon = _detail!.salon;
    unawaited(shareFrom(origin, null, [salon.name, ?salon.address].join('\n'), salon.name));
  }

  Future<void> _book() async {
    reportMarketingEvent(signedInGrowthOf(context), 'booking_started',
        dedupeKey: marketingEventKey('bs'), props: {'service': _draft.ids.first}, service: beautyDirection);
    final result = await Navigator.of(context).push<String>(MaterialPageRoute<String>(
      builder: (_) => ConfirmScreen(store: widget.store, salon: _detail!.salon, draft: _draft),
    ));
    if (!mounted || result == null) return;
    // The chosen time was lost: show why and offer the current ones.
    setState(() {
      _draft = _draft.withSlot(null);
      _slotsVersion++;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Strings.of(context)[result])));
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return BeautyPage(
      safeTop: detail == null,
      bottom: detail == null || _draft.services.isEmpty ? null : (context) => BookingBar(draft: _draft, onBook: _book),
      builder: (context) {
        if (detail == null) return _pending(context);
        return ListenableBuilder(
          listenable: widget.store,
          builder: (context, _) => ListView(
            key: const Key('salon-page'),
            padding: EdgeInsets.zero,
            children: [
              SalonGallery(detail: detail, favorite: widget.store.isFavorite(detail.salon.id), onFavorite: _favorite, onShare: _share),
              SalonSummary(detail: detail, onReviews: () => _select(SalonTab.reviews)),
              SalonTabBar(current: _tab, onSelected: _select),
              ..._content(context, detail),
              SizedBox(height: context.hpx(48)),
            ],
          ),
        );
      },
    );
  }

  Widget _pending(BuildContext context) {
    final s = Strings.of(context);
    final error = _error;
    return Column(children: [
      ZCheckoutHeader(title: s['beTitle'], backLabel: s['detailsBack'], onBack: () => Navigator.of(context).maybePop()),
      Expanded(
        child: error == null
            ? const Center(key: Key('salon-loading'), child: CircularProgressIndicator())
            : ListView(children: [
                BeautyMessage(key: const Key('salon-error'), icon: Icons.cloud_off_rounded, title: error.offline ? errorText(s, error) : s['beLoadFailed'], action: s['retry'], onAction: _load),
              ]),
      ),
    ]);
  }

  List<Widget> _content(BuildContext context, SalonDetail detail) {
    final s = Strings.of(context);
    switch (_tab) {
      case SalonTab.reviews:
        final page = _reviews;
        return [SalonReviewList(page: page, failed: _reviewsFailed, onRetry: _loadReviews, onMore: page?.hasNext == true ? () => _loadReviews(page: _reviewPage + 1) : null)];
      case SalonTab.about:
        return [SalonAbout(detail: detail)];
      case SalonTab.masters:
        return detail.masters.isEmpty ? [BeautyMessage(icon: Icons.person_outline_rounded, title: s['beNoMasters'])] : _masters(context, detail);
      case SalonTab.services:
        return detail.services.isEmpty ? [BeautyMessage(icon: Icons.content_cut_rounded, title: s['beNoServices'])] : _services(context, detail);
    }
  }

  List<Widget> _masters(BuildContext context, SalonDetail detail) => [
        beautySectionTitle(context, Strings.of(context)['beChooseMaster']),
        MasterStrip(masters: [for (final m in detail.masters) if (_able?.contains(m.id) ?? true) m], selected: _draft.master?.id, onSelected: (m) => setState(() => _draft = _draft.withMaster(m))),
      ];

  List<Widget> _services(BuildContext context, SalonDetail detail) {
    final s = Strings.of(context);
    final u = context.hpx;
    final c = ZHomeColors.of(context);
    return [
      beautySectionTitle(context, s['beChooseServices']),
      for (final o in detail.services) ServiceRow(offer: o, selected: _draft.has(o), onTap: () => _toggle(o)),
      if (detail.masters.isNotEmpty) ..._masters(context, detail),
      beautySectionTitle(context, s['beWhen']),
      SlotPicker(
        key: ValueKey(_slotsVersion),
        load: (day) => widget.store.api.slots(widget.salonId, _draft.ids, day, specialistId: _draft.master?.id),
        next: () => widget.store.api.nextSlot(widget.salonId, _draft.ids, specialistId: _draft.master?.id),
        serviceIds: _draft.ids,
        specialistId: _draft.master?.id,
        selected: _draft.slot,
        openWeekdays: detail.hours.isEmpty ? null : {for (final h in detail.hours) h.weekday},
        onSelected: (slot) => setState(() => _draft = _draft.withSlot(slot)),
      ),
      if (_draft.priceFrom)
        Padding(padding: EdgeInsets.fromLTRB(u(37), u(28), u(37), 0), child: Text(s['beFromNote'], key: const Key('salon-from-note'), style: zHomeText(size: u(26), color: c.hint, height: 1.3))),
      Padding(
        padding: EdgeInsets.fromLTRB(u(37), u(28), u(37), 0),
        child: Row(children: [
          Icon(Icons.verified_user_outlined, color: c.accent, size: u(36)),
          SizedBox(width: u(12)),
          Expanded(child: Text(s['bePayNote'], style: zHomeText(size: u(26), color: c.hint, height: 1.3))),
        ]),
      ),
    ];
  }
}
